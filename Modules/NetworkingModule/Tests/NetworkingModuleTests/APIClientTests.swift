import Foundation
import Testing
@testable import NetworkingModule

private struct Product: Codable, Sendable, Equatable {
    let id: String
    let name: String
}

@Suite("APIClient + StubTransport")
struct APIClientTests {
    private let baseURL = URL(string: "https://api.appmodulekit.dev")!

    @Test("Routes with parameters are matched and decoded")
    func routeParameters() async throws {
        let server = StubTransport(latency: .zero)
        server.on(.get, "/products/:id") { request in
            .json(Product(id: request.parameters["id"]!, name: "Speaker"))
        }
        let client = APIClient(baseURL: baseURL, transport: server)

        let product = try await client.send(Endpoint<Product>(path: "/products/p-7"))
        #expect(product == Product(id: "p-7", name: "Speaker"))
    }

    @Test("Interceptors run before the request is sent")
    func interceptors() async throws {
        let server = StubTransport(latency: .zero)
        server.on(.get, "/me") { request in
            guard request.bearerToken == "token-123" else { return .error(401, "Unauthorized") }
            return .json(["ok": true])
        }
        let authorized = APIClient(baseURL: baseURL, transport: server, interceptors: [
            ClosureInterceptor { request in
                var request = request
                request.setValue("Bearer token-123", forHTTPHeaderField: "Authorization")
                return request
            },
        ])
        let anonymous = APIClient(baseURL: baseURL, transport: server)

        let body = try await authorized.send(Endpoint<[String: Bool]>(path: "/me"))
        #expect(body["ok"] == true)
        await #expect(throws: NetworkError.unauthorized) {
            _ = try await anonymous.send(Endpoint<[String: Bool]>(path: "/me"))
        }
    }

    @Test("JSON bodies reach the handler and server errors surface their message")
    func bodiesAndErrors() async throws {
        let server = StubTransport(latency: .zero)
        server.on(.post, "/products") { request in
            let product = try request.decodeBody(Product.self)
            return product.name.isEmpty ? .error(422, "Name is required") : .json(product, status: 201)
        }
        let client = APIClient(baseURL: baseURL, transport: server)

        let created = try await client.send(Endpoint<Product>.json(.post, path: "/products", body: Product(id: "1", name: "Lamp")))
        #expect(created.name == "Lamp")
        await #expect(throws: NetworkError.httpStatus(422, message: "Name is required")) {
            _ = try await client.send(Endpoint<Product>.json(.post, path: "/products", body: Product(id: "2", name: "")))
        }
        await #expect(throws: NetworkError.httpStatus(404, message: "No stub for GET /missing")) {
            _ = try await client.send(Endpoint<Product>(path: "/missing"))
        }
    }
}
