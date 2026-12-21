import Foundation
import NetworkingModule

enum PaymentAPI {
    struct ChargeRequest: Codable, Sendable {
        let amount: Decimal
        let currencyCode: String
        let reference: String
        let methodID: String
    }

    struct ChargeResponse: Codable, Sendable {
        let id: String
        let date: Date
    }

    static func charge(_ request: ChargeRequest) throws -> Endpoint<ChargeResponse> {
        try .json(.post, path: "/payments", body: request)
    }
}

/// The demo payments server. It refuses calls without the Login token, which shows the
/// token travelling from LoginModule to PaymentModule through ModuleKit.
enum PaymentBackend {
    static let declineAbove: Decimal = 5_000

    static func install(on server: StubTransport) {
        server.on(.post, "/payments") { request in
            guard let token = request.bearerToken, token.hasPrefix("token-") else {
                return .error(401, "Missing or invalid access token.")
            }
            let charge = try request.decodeBody(PaymentAPI.ChargeRequest.self)
            guard charge.amount > 0 else { return .error(422, "The amount must be positive.") }
            guard charge.amount <= declineAbove else {
                return .error(402, "Card declined: amount above the \(declineAbove) limit.")
            }
            let id = "PAY-" + UUID().uuidString.prefix(8).uppercased()
            return .json(PaymentAPI.ChargeResponse(id: id, date: Date()), status: 201)
        }
    }
}
