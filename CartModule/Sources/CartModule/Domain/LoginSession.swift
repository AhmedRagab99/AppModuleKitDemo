import Foundation
import ModuleKit

// The session as Cart reads it from LoginModule's logic
// (`resolver.execute(module: "LoginModule", operation: "currentSession")`), with only the
// fields Cart uses. Cart does not import LoginModule.

/// The signed-in user, as the checkout review shows it.
struct LoginUserModel: ModuleKitModel, Hashable {
    let id: String
    let fullName: String
    let phoneNumber: String
    let deliveryAddress: String
}

struct LoginSessionModel: ModuleKitModel, Hashable {
    let user: LoginUserModel?

    static let signedOut = LoginSessionModel(user: nil)
}
