import Foundation

public enum HTTPMethod: String, Sendable {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
}

/// A typed description of one API call.
public struct Endpoint<Response: Decodable & Sendable>: Sendable {
    public var method: HTTPMethod
    public var path: String
    public var query: [String: String]
    public var headers: [String: String]
    public var body: Data?

    public init(method: HTTPMethod = .get, path: String, query: [String: String] = [:], headers: [String: String] = [:], body: Data? = nil) {
        self.method = method
        self.path = path
        self.query = query
        self.headers = headers
        self.body = body
    }

    /// An endpoint with a JSON body.
    public static func json<Body: Encodable>(_ method: HTTPMethod, path: String, body: Body) throws -> Endpoint {
        Endpoint(
            method: method,
            path: path,
            headers: ["Content-Type": "application/json"],
            body: try JSONCoding.encoder.encode(body)
        )
    }
}

/// Shared JSON configuration (ISO-8601 dates on both sides).
public enum JSONCoding {
    public static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    public static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

public enum NetworkError: Error, Equatable, LocalizedError {
    case invalidURL(String)
    case invalidResponse
    case unauthorized
    case httpStatus(Int, message: String?)
    case decoding(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL(let path): "Invalid URL for \(path)."
        case .invalidResponse: "The server sent an invalid response."
        case .unauthorized: "Your session has expired. Please sign in again."
        case let .httpStatus(code, message): message ?? "Request failed with status \(code)."
        case .decoding(let details): "Could not read the server response (\(details))."
        }
    }
}
