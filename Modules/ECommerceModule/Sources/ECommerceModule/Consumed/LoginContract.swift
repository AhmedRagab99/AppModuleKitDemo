import Foundation
import ModuleKit

// ECommerceModule's mirror of LoginModule's contract (LoginModule/Sources/LoginModule/
// Contract/LoginContract.swift). ECommerceModule does not import LoginModule: these
// declarations repeat the module id, API names and data keys it uses, and the models hold
// only the fields the shop reads. ModuleKit routes the calls by module id and API name and
// converts the models through Codable.

extension ModuleIdentifier {
    static let login: ModuleIdentifier = "LoginModule"
}

enum LoginModuleLogicProviders: String, LogicProviderApis {
    /// The current session (signed out when nobody is signed in).
    case currentSession
    /// Bearer token for API calls; throws `ModuleKitError.unauthenticated` otherwise.
    case accessToken

    static let moduleIdentifier: ModuleIdentifier = .login

    var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .currentSession: LoginSessionModel.self
        case .accessToken: String.self
        }
    }
}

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

enum LoginModuleJourneys: String, JourneyProviderApis {
    /// Sign in (or sign up). Completes with `LoginSessionModel`.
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

    func accessToken() async throws -> String {
        try await execute(.accessToken)
    }
}
