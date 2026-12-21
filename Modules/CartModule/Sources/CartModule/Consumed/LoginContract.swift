import Foundation
import ModuleKit

// CartModule's mirror of LoginModule's contract (LoginModule/Sources/LoginModule/Contract/
// LoginContract.swift). CartModule does not import LoginModule: these declarations repeat
// the module id, API names and data keys it uses, and the models hold only the fields Cart
// reads. ModuleKit routes the calls by module id and API name and converts the models
// through Codable.

extension ModuleIdentifier {
    static let login: ModuleIdentifier = "LoginModule"
}

enum LoginModuleLogicProviders: String, LogicProviderApis {
    case currentSession
    case isAuthenticated
    case currentUser

    static let moduleIdentifier: ModuleIdentifier = .login

    var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .currentSession: LoginSessionModel.self
        case .isAuthenticated: Bool.self
        case .currentUser: LoginUserModel.self
        }
    }
}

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

enum LoginModuleJourneys: String, JourneyProviderApis {
    case signIn

    static let moduleIdentifier: ModuleIdentifier = .login

    enum DataKeys {
        static let reason = "login.journey.reason"
    }
}

extension ModuleKitEvent.Name {
    /// payload: `isAuthenticated` ("true"/"false"), `userID`.
    static let sessionDidChange: Self = "login.sessionDidChange"
}

extension ModuleKitResolver {
    var login: ModuleKitLogicClient<LoginModuleLogicProviders> {
        logic(LoginModuleLogicProviders.self)
    }
}

extension ModuleKitLogicClient where Api == LoginModuleLogicProviders {
    /// The current session, or `.signedOut` when Login is unavailable.
    func currentSession() async -> LoginSessionModel {
        (try? await execute(.currentSession, as: LoginSessionModel.self)) ?? .signedOut
    }

    func isAuthenticated() async -> Bool {
        (try? await execute(.isAuthenticated, as: Bool.self)) ?? false
    }

    func currentUser() async throws -> LoginUserModel {
        try await execute(.currentUser)
    }
}
