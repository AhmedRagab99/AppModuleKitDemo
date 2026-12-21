import Foundation
import ModuleKit

// LoginModule's public contract: what other modules may ask of it.
//
// Every other module uses it to know who the user is, to get an access token for its API
// calls, and to ask for sign-in when needed. They cannot import LoginModule, so each one
// keeps a mirror of the parts it uses in its own `Consumed/LoginContract.swift`, with the
// same module id, API names and data keys. Renaming a case or a key here is a breaking
// change for those mirrors.

extension ModuleIdentifier {
    public static let login: ModuleIdentifier = "LoginModule"
}

// MARK: - Logic

public enum LoginModuleLogicProviders: String, LogicProviderApis {
    /// The current session (signed out when nobody is signed in).
    case currentSession
    case isAuthenticated
    /// The signed-in user; throws `ModuleKitError.unauthenticated` otherwise.
    case currentUser
    /// Bearer token for API calls; throws `ModuleKitError.unauthenticated` otherwise.
    case accessToken
    case signIn
    case signUp
    case signOut

    public static let moduleIdentifier: ModuleIdentifier = .login

    public var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .currentSession, .signIn, .signUp: LoginSessionModel.self
        case .isAuthenticated, .signOut: Bool.self
        case .currentUser: LoginUserModel.self
        case .accessToken: String.self
        }
    }

    public var requiredAdditionalDataKeys: [String] {
        switch self {
        case .signIn: [DataKeys.email, DataKeys.password]
        case .signUp: [DataKeys.fullName, DataKeys.email, DataKeys.password]
        default: []
        }
    }

    public var additionalDataTypes: [String: any ModuleKitModel.Type] {
        switch self {
        case .signIn: [DataKeys.email: String.self, DataKeys.password: String.self]
        case .signUp: [DataKeys.fullName: String.self, DataKeys.email: String.self, DataKeys.password: String.self, DataKeys.phoneNumber: String.self]
        default: [:]
        }
    }

    public enum DataKeys {
        /// `String`
        public static let email = "login.email"
        /// `String`
        public static let password = "login.password"
        /// `String`
        public static let fullName = "login.fullName"
        /// `String` (optional for `.signUp`)
        public static let phoneNumber = "login.phoneNumber"
    }
}

// MARK: - Models

public struct LoginUserModel: ModuleKitModel, Hashable, Identifiable {
    public let id: String
    public var fullName: String
    public var email: String
    public var phoneNumber: String
    public var deliveryAddress: String
    public var memberSince: Date

    public init(id: String, fullName: String, email: String, phoneNumber: String, deliveryAddress: String, memberSince: Date) {
        self.id = id
        self.fullName = fullName
        self.email = email
        self.phoneNumber = phoneNumber
        self.deliveryAddress = deliveryAddress
        self.memberSince = memberSince
    }

    public var firstName: String {
        fullName.split(separator: " ").first.map(String.init) ?? fullName
    }

    public var initials: String {
        fullName.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
    }
}

public struct LoginSessionModel: ModuleKitModel, Hashable {
    public let user: LoginUserModel?
    public let accessToken: String?
    public let expiresAt: Date?

    public init(user: LoginUserModel?, accessToken: String?, expiresAt: Date?) {
        self.user = user
        self.accessToken = accessToken
        self.expiresAt = expiresAt
    }

    public var isAuthenticated: Bool {
        guard user != nil, accessToken != nil else { return false }
        return expiresAt.map { $0 > Date() } ?? true
    }

    public static let signedOut = LoginSessionModel(user: nil, accessToken: nil, expiresAt: nil)
}

// MARK: - Screens & journeys

public enum LoginModulePresentations: String, PresentationProviderApis {
    case account
    case signIn
    case signUp
    case forgotPassword

    public static let moduleIdentifier: ModuleIdentifier = .login
}

public enum LoginModuleJourneys: String, JourneyProviderApis {
    /// Sign in (or sign up). Completes with `LoginSessionModel`.
    case signIn

    public static let moduleIdentifier: ModuleIdentifier = .login

    public enum DataKeys {
        /// `String` (optional): why the caller needs a signed-in user ("Sign in to pay").
        public static let reason = "login.journey.reason"
    }
}

// MARK: - Events

extension ModuleKitEvent.Name {
    /// payload: `isAuthenticated` ("true"/"false"), `userID`.
    public static let sessionDidChange: Self = "login.sessionDidChange"
}

// MARK: - Namespace

extension ModuleProvidersNameSpace {
    public enum Login {
        public typealias Logic = LoginModuleLogicProviders
        public typealias Screens = LoginModulePresentations
        public typealias Journeys = LoginModuleJourneys
    }
}

// MARK: - Shortcuts (for hosts and runners; other modules declare their own)

extension ModuleKitResolver {
    /// `resolver.login.currentSession()`: the most used client in the app.
    public var login: ModuleKitLogicClient<LoginModuleLogicProviders> {
        logic(LoginModuleLogicProviders.self)
    }
}

extension ModuleKitLogicClient where Api == LoginModuleLogicProviders {
    /// The current session, or `.signedOut` when Login is unavailable.
    public func currentSession() async -> LoginSessionModel {
        (try? await execute(.currentSession, as: LoginSessionModel.self)) ?? .signedOut
    }

    public func isAuthenticated() async -> Bool {
        (try? await execute(.isAuthenticated, as: Bool.self)) ?? false
    }

    public func currentUser() async throws -> LoginUserModel {
        try await execute(.currentUser)
    }

    public func accessToken() async throws -> String {
        try await execute(.accessToken)
    }
}
