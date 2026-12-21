import Foundation
import ModuleKit

// The mock consumer's mirror of LoginModule's contract, declared the way Cart, Payment
// and the other modules declare theirs. MockConsumerModule.swift does not import
// LoginModule: the mirror repeats the module id, API names and data keys, and ModuleKit
// routes each call to the real LoginModule and converts the models through Codable.
//
// The module id is a literal here: LoginRunnerApp.swift imports LoginModule, whose public
// `ModuleIdentifier.login` would make a second `.login` ambiguous in this target.

enum LoginModuleLogicProviders: String, LogicProviderApis {
    case currentSession
    case isAuthenticated
    case currentUser
    case accessToken
    case signOut

    static let moduleIdentifier: ModuleIdentifier = "LoginModule"

    var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .currentSession: LoginSessionModel.self
        case .isAuthenticated, .signOut: Bool.self
        case .currentUser: LoginUserModel.self
        case .accessToken: String.self
        }
    }
}

struct LoginUserModel: ModuleKitModel, Hashable {
    let id: String
    let fullName: String
    let email: String
}

struct LoginSessionModel: ModuleKitModel, Hashable {
    let user: LoginUserModel?
    let expiresAt: Date?
}

enum LoginModuleJourneys: String, JourneyProviderApis {
    case signIn

    static let moduleIdentifier: ModuleIdentifier = "LoginModule"

    enum DataKeys {
        static let reason = "login.journey.reason"
    }
}
