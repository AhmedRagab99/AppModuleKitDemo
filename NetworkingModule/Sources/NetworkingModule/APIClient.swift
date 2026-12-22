import Foundation

/// Sends `URLRequest`s. Swap implementations to go from a real backend to stubs.
public protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// Mutates outgoing requests (auth headers, tracing ids, locale...).
public protocol RequestInterceptor: Sendable {
    func adapt(_ request: URLRequest) async throws -> URLRequest
}

/// An interceptor built from a closure, handy for adding headers that come from another module:
/// ```swift
/// ClosureInterceptor { request in
///     var request = request
///     let token = try await resolver.execute(module: "LoginModule", operation: "accessToken").decode(String.self)
///     request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
///     return request
/// }
/// ```
public struct ClosureInterceptor: RequestInterceptor {
    private let body: @Sendable (URLRequest) async throws -> URLRequest

    public init(_ body: @escaping @Sendable (URLRequest) async throws -> URLRequest) {
        self.body = body
    }

    public func adapt(_ request: URLRequest) async throws -> URLRequest {
        try await body(request)
    }
}

public struct URLSessionTransport: HTTPTransport {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw NetworkError.invalidResponse }
        return (data, http)
    }
}

/// Builds requests from endpoints, runs interceptors, checks status codes and decodes JSON.
public final class APIClient: Sendable {
    public let baseURL: URL
    private let transport: any HTTPTransport
    private let interceptors: [any RequestInterceptor]

    public init(baseURL: URL, transport: any HTTPTransport = URLSessionTransport(), interceptors: [any RequestInterceptor] = []) {
        self.baseURL = baseURL
        self.transport = transport
        self.interceptors = interceptors
    }

    public func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        var request = try makeRequest(for: endpoint)
        for interceptor in interceptors {
            request = try await interceptor.adapt(request)
        }

        let (data, response) = try await transport.send(request)
        switch response.statusCode {
        case 200..<300:
            break
        case 401:
            throw NetworkError.unauthorized
        default:
            let message = (try? JSONCoding.decoder.decode(ErrorBody.self, from: data))?.message
            throw NetworkError.httpStatus(response.statusCode, message: message)
        }

        do {
            return try JSONCoding.decoder.decode(Response.self, from: data)
        } catch {
            throw NetworkError.decoding(String(describing: error))
        }
    }

    private func makeRequest<Response>(for endpoint: Endpoint<Response>) throws -> URLRequest {
        guard var components = URLComponents(url: baseURL.appendingPathComponent(endpoint.path), resolvingAgainstBaseURL: false) else {
            throw NetworkError.invalidURL(endpoint.path)
        }
        if !endpoint.query.isEmpty {
            components.queryItems = endpoint.query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components.url else { throw NetworkError.invalidURL(endpoint.path) }

        var request = URLRequest(url: url)
        request.httpMethod = endpoint.method.rawValue
        request.httpBody = endpoint.body
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        for (field, value) in endpoint.headers {
            request.setValue(value, forHTTPHeaderField: field)
        }
        return request
    }
}

/// `{"message": "..."}` error payloads.
public struct ErrorBody: Codable, Sendable {
    public let message: String
    public init(message: String) { self.message = message }
}
