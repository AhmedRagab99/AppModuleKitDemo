import Foundation
import ModuleKit

// TelecomModule's mirror of LoginModule's contract (LoginModule/Sources/LoginModule/
// Contract/LoginContract.swift). The module does not import LoginModule: these
// declarations repeat the module id, API names and data keys it uses, and the user model
// holds only the phone number of the line. ModuleKit routes the calls by module id and API
// name and converts the models through Codable.

extension ModuleIdentifier {
    static let login: ModuleIdentifier = "LoginModule"
}

enum LoginModuleLogicProviders: String, LogicProviderApis {
    case isAuthenticated
    /// Throws `ModuleKitError.unauthenticated` when nobody is signed in.
    case currentUser

    static let moduleIdentifier: ModuleIdentifier = .login

    var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .isAuthenticated: Bool.self
        case .currentUser: LoginUserModel.self
        }
    }
}

/// The line's owner.
struct LoginUserModel: ModuleKitModel, Hashable {
    let id: String
    let phoneNumber: String
}

enum LoginModuleJourneys: String, JourneyProviderApis {
    case signIn

    static let moduleIdentifier: ModuleIdentifier = .login

    enum DataKeys {
        static let reason = "login.journey.reason"
    }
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
    func isAuthenticated() async -> Bool {
        (try? await execute(.isAuthenticated, as: Bool.self)) ?? false
    }

    func currentUser() async throws -> LoginUserModel {
        try await execute(.currentUser)
    }
}
