import Foundation
import ModuleKit

// AppModule's mirror of LoginModule's contract (LoginModule/Sources/LoginModule/Contract/
// LoginContract.swift). The shell does not import LoginModule: these declarations repeat
// the module id, API names and data keys it uses, and the models hold only the fields the
// home and settings screens show. ModuleKit routes the calls by module id and API name and
// converts the models through Codable.

extension ModuleIdentifier {
    static let login: ModuleIdentifier = "LoginModule"
}

enum LoginModuleLogicProviders: String, LogicProviderApis {
    /// The current session (signed out when nobody is signed in).
    case currentSession
    case signOut

    static let moduleIdentifier: ModuleIdentifier = .login

    var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .currentSession: LoginSessionModel.self
        case .signOut: Bool.self
        }
    }
}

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
    /// The current session, or `.signedOut` when Login is unavailable.
    func currentSession() async -> LoginSessionModel {
        (try? await execute(.currentSession, as: LoginSessionModel.self)) ?? .signedOut
    }
}
