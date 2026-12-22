import Foundation
import ModuleKit

// The session as the shell reads it from LoginModule's logic
// (`resolver.execute(module: "LoginModule", operation: "currentSession")`), with only the
// fields the home and settings screens show. AppModule does not import LoginModule.

struct LoginUserModel: ModuleKitModel, Hashable {
    let id: String
    let fullName: String
    let email: String
    let deliveryAddress: String

    var firstName: String {
        fullName.split(separator: " ").first.map(String.init) ?? fullName
    }

    var initials: String {
        fullName.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
    }
}

struct LoginSessionModel: ModuleKitModel, Hashable {
    let user: LoginUserModel?

    static let signedOut = LoginSessionModel(user: nil)
}
