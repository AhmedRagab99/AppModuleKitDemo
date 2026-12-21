import Foundation
import ModuleKit

// PaymentModule's mirror of LoginModule's contract (LoginModule/Sources/LoginModule/
// Contract/LoginContract.swift). PaymentModule does not import LoginModule: these
// declarations repeat the module id, API names and data keys it uses, and the user model
// holds only the fields Payment reads. ModuleKit routes the calls by module id and API
// name and converts the models through Codable.

extension ModuleIdentifier {
    static let login: ModuleIdentifier = "LoginModule"
}

enum LoginModuleLogicProviders: String, LogicProviderApis {
    case isAuthenticated
    /// Throws `ModuleKitError.unauthenticated` when nobody is signed in.
    case currentUser
    /// Bearer token for API calls; throws `ModuleKitError.unauthenticated` otherwise.
    case accessToken

    static let moduleIdentifier: ModuleIdentifier = .login

    var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .isAuthenticated: Bool.self
        case .currentUser: LoginUserModel.self
        case .accessToken: String.self
        }
    }
}

/// The payer, as the payment page and the receipt show it.
struct LoginUserModel: ModuleKitModel, Hashable {
    let id: String
    let fullName: String
    let email: String
}

enum LoginModuleJourneys: String, JourneyProviderApis {
    case signIn

    static let moduleIdentifier: ModuleIdentifier = .login

    enum DataKeys {
        static let reason = "login.journey.reason"
    }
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

    func accessToken() async throws -> String {
        try await execute(.accessToken)
    }
}
