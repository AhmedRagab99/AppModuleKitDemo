import Foundation

/// An in-process "server": routes requests to handlers, with simulated latency.
///
/// The demo modules register their backend this way, so the whole app runs offline
/// while still going through real request building, interceptors and decoding.
/// ```swift
/// let server = StubTransport()
/// server.on(.get, "/products/:id") { request in
///     .json(product(id: request.parameters["id"]!))
/// }
/// ```
public final class StubTransport: HTTPTransport, @unchecked Sendable {
    public struct Request: Sendable {
        public let method: HTTPMethod
        public let path: String
        public let parameters: [String: String]
        public let query: [String: String]
        public let headers: [String: String]
        public let body: Data?

        /// Decodes the JSON body.
        public func decodeBody<Body: Decodable>(_ type: Body.Type) throws -> Body {
            guard let body else { throw NetworkError.decoding("empty body") }
            return try JSONCoding.decoder.decode(Body.self, from: body)
        }

        /// The bearer token sent in the `Authorization` header.
        public var bearerToken: String? {
            guard let header = headers["Authorization"], header.hasPrefix("Bearer ") else { return nil }
            return String(header.dropFirst("Bearer ".count))
        }
    }

    public struct Response: Sendable {
        public let statusCode: Int
        public let body: Data

        public init(statusCode: Int, body: Data) {
            self.statusCode = statusCode
            self.body = body
        }

        public static func json<Value: Encodable>(_ value: Value, status: Int = 200) -> Response {
            Response(statusCode: status, body: (try? JSONCoding.encoder.encode(value)) ?? Data())
        }

        public static func error(_ status: Int, _ message: String) -> Response {
            json(ErrorBody(message: message), status: status)
        }
    }

    public typealias Handler = @Sendable (Request) async throws -> Response

    private struct Route {
        let method: HTTPMethod
        let segments: [String]
        let handler: Handler
    }

    private let lock = NSLock()
    private var routes: [Route] = []
    private let latency: Duration

    public init(latency: Duration = .milliseconds(250)) {
        self.latency = latency
    }

    /// Registers a handler. Path segments starting with `:` are captured as parameters.
    public func on(_ method: HTTPMethod, _ path: String, handler: @escaping Handler) {
        let route = Route(method: method, segments: Self.segments(of: path), handler: handler)
        lock.lock()
        routes.append(route)
        lock.unlock()
    }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        guard let url = request.url, let method = HTTPMethod(rawValue: request.httpMethod ?? "GET") else {
            throw NetworkError.invalidResponse
        }
        if latency > .zero {
            try await Task.sleep(for: latency)
        }

        let segments = Self.segments(of: url.path)
        let candidates = registeredRoutes()

        var response = Response.error(404, "No stub for \(method.rawValue) \(url.path)")
        for route in candidates where route.method == method {
            guard let parameters = Self.match(route.segments, segments) else { continue }
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
                .reduce(into: [String: String]()) { $0[$1.name] = $1.value ?? "" } ?? [:]
            let stubRequest = Request(
                method: method,
                path: url.path,
                parameters: parameters,
                query: query,
                headers: request.allHTTPHeaderFields ?? [:],
                body: request.httpBody
            )
            do {
                response = try await route.handler(stubRequest)
            } catch {
                response = .error(400, error.localizedDescription)
            }
            break
        }

        let http = HTTPURLResponse(url: url, statusCode: response.statusCode, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])!
        return (response.body, http)
    }

    private func registeredRoutes() -> [Route] {
        lock.lock()
        defer { lock.unlock() }
        return routes
    }

    private static func segments(of path: String) -> [String] {
        path.split(separator: "/").map(String.init)
    }

    private static func match(_ pattern: [String], _ path: [String]) -> [String: String]? {
        guard pattern.count == path.count else { return nil }
        var parameters: [String: String] = [:]
        for (expected, actual) in zip(pattern, path) {
            if expected.hasPrefix(":") {
                parameters[String(expected.dropFirst())] = actual.removingPercentEncoding ?? actual
            } else if expected != actual {
                return nil
            }
        }
        return parameters
    }
}
