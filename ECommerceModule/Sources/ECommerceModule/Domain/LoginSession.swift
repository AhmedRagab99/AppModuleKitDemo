import Foundation
import ModuleKit

// The session as the shop reads it from LoginModule's logic
// (`resolver.execute(module: "LoginModule", operation: "currentSession")`), with only the
// fields the shop uses. ECommerce does not import LoginModule.

struct LoginUserModel: ModuleKitModel, Hashable {
    let id: String
    let fullName: String

    var firstName: String {
        fullName.split(separator: " ").first.map(String.init) ?? fullName
    }
}

struct LoginSessionModel: ModuleKitModel, Hashable {
    let user: LoginUserModel?
    let accessToken: String?
    let expiresAt: Date?

    var isAuthenticated: Bool {
        guard user != nil, accessToken != nil else { return false }
        return expiresAt.map { $0 > Date() } ?? true
    }

    static let signedOut = LoginSessionModel(user: nil, accessToken: nil, expiresAt: nil)
}
