import Foundation
import ModuleKit

// FoodMarketPlaceModule's mirror of LoginModule's contract (LoginModule/Sources/
// LoginModule/Contract/LoginContract.swift). The module does not import LoginModule: these
// declarations repeat the module id and API names it uses, and the user model holds only
// the delivery address. ModuleKit routes the calls by module id and API name and converts
// the models through Codable.

extension ModuleIdentifier {
    static let login: ModuleIdentifier = "LoginModule"
}

enum LoginModuleLogicProviders: String, LogicProviderApis {
    /// Throws `ModuleKitError.unauthenticated` when nobody is signed in.
    case currentUser
    /// Bearer token for API calls; throws `ModuleKitError.unauthenticated` otherwise.
    case accessToken

    static let moduleIdentifier: ModuleIdentifier = .login

    var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .currentUser: LoginUserModel.self
        case .accessToken: String.self
        }
    }
}

/// Where food is delivered.
struct LoginUserModel: ModuleKitModel, Hashable {
    let id: String
    let deliveryAddress: String
}

extension ModuleKitEvent.Name {
    static let sessionDidChange: Self = "login.sessionDidChange"
}

extension ModuleKitResolver {
    var login: ModuleKitLogicClient<LoginModuleLogicProviders> {
        logic(LoginModuleLogicProviders.self)
    }
}

extension ModuleKitLogicClient where Api == LoginModuleLogicProviders {
    func currentUser() async throws -> LoginUserModel {
        try await execute(.currentUser)
    }

    func accessToken() async throws -> String {
        try await execute(.accessToken)
    }
}
