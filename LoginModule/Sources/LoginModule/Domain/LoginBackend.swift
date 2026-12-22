import Foundation
import ModuleKit
import NetworkingModule

/// Endpoints of the auth API.
enum LoginAPI {
    struct Credentials: Codable, Sendable {
        let email: String
        let password: String
    }

    struct Registration: Codable, Sendable {
        let fullName: String
        let email: String
        let phoneNumber: String
        let password: String
    }

    struct ResetRequest: Codable, Sendable {
        let email: String
    }

    struct Message: Codable, Sendable {
        let message: String
    }

    static func signIn(email: String, password: String) throws -> Endpoint<LoginSessionModel> {
        try .json(.post, path: "/auth/sign-in", body: Credentials(email: email, password: password))
    }

    static func signUp(fullName: String, email: String, phoneNumber: String, password: String) throws -> Endpoint<LoginSessionModel> {
        try .json(.post, path: "/auth/sign-up", body: Registration(fullName: fullName, email: email, phoneNumber: phoneNumber, password: password))
    }

    static func resetPassword(email: String) throws -> Endpoint<Message> {
        try .json(.post, path: "/auth/password-reset", body: ResetRequest(email: email))
    }
}

/// The demo auth server, running in-process behind `StubTransport`.
actor LoginBackend {
    static let demoEmail = "demo@appmodulekit.dev"
    static let demoPassword = "password123"

    private struct Account {
        let user: LoginUserModel
        let password: String
    }

    private var accounts: [String: Account] = [
        demoEmail: Account(
            user: LoginUserModel(
                id: "user-001",
                fullName: "Alex Morgan",
                email: demoEmail,
                phoneNumber: "+1 415 555 0134",
                deliveryAddress: "1 Infinite Loop, Cupertino",
                memberSince: Date(timeIntervalSince1970: 1_640_995_200)
            ),
            password: demoPassword
        ),
    ]

    static func install(on server: StubTransport) {
        let backend = LoginBackend()
        server.on(.post, "/auth/sign-in") { request in
            await backend.signIn(try request.decodeBody(LoginAPI.Credentials.self))
        }
        server.on(.post, "/auth/sign-up") { request in
            await backend.signUp(try request.decodeBody(LoginAPI.Registration.self))
        }
        server.on(.post, "/auth/password-reset") { request in
            let body = try request.decodeBody(LoginAPI.ResetRequest.self)
            guard body.email.contains("@") else { return .error(422, "Enter a valid email address.") }
            return .json(LoginAPI.Message(message: "If \(body.email) has an account, a reset link is on its way."))
        }
    }

    private func signIn(_ credentials: LoginAPI.Credentials) -> StubTransport.Response {
        guard let account = accounts[credentials.email.lowercased()], account.password == credentials.password else {
            return .error(401, "Wrong email or password. Try \(Self.demoEmail) / \(Self.demoPassword).")
        }
        return .json(Self.session(for: account.user))
    }

    private func signUp(_ registration: LoginAPI.Registration) -> StubTransport.Response {
        let email = registration.email.lowercased()
        guard registration.fullName.count >= 2 else { return .error(422, "Enter your full name.") }
        guard email.contains("@"), email.contains(".") else { return .error(422, "Enter a valid email address.") }
        guard registration.password.count >= 8 else { return .error(422, "Use at least 8 characters for the password.") }
        guard accounts[email] == nil else { return .error(409, "An account with this email already exists.") }

        let user = LoginUserModel(
            id: "user-\(UUID().uuidString.prefix(8).lowercased())",
            fullName: registration.fullName,
            email: email,
            phoneNumber: registration.phoneNumber.isEmpty ? "+1 415 555 0199" : registration.phoneNumber,
            deliveryAddress: "221B Baker Street, London",
            memberSince: Date()
        )
        accounts[email] = Account(user: user, password: registration.password)
        return .json(Self.session(for: user), status: 201)
    }

    private static func session(for user: LoginUserModel) -> LoginSessionModel {
        LoginSessionModel(
            user: user,
            accessToken: "token-\(UUID().uuidString.lowercased())",
            expiresAt: Date().addingTimeInterval(7 * 24 * 3_600)
        )
    }
}
