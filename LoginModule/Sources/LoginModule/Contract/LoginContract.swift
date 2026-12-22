import Foundation
import ModuleKit

// LoginModule's public contract: what other modules may ask of it.
//
// Logic: other modules call `resolver.execute(module: "LoginModule", operation:, payload:)`
// and decode the JSON response into their own model, with only the fields they read. Operations (payload → response model):
//   currentSession                                  → LoginSessionModel
//   isAuthenticated                                 → Bool
//   currentUser                                     → LoginUserModel (throws unauthenticated)
//   accessToken                                     → String (throws unauthenticated)
//   signIn   { email, password }                    → LoginSessionModel
//   signUp   { fullName, email, password, phoneNumber? } → LoginSessionModel
//   signOut                                         → Bool
// Renaming an operation or a JSON field breaks callers when they run, not when they compile.
//
// Login's screens are its own: other modules never open them. The user signs in on the
// Account screen (the shell opens it like any module's entry screen).

extension ModuleIdentifier {
    public static let login: ModuleIdentifier = "LoginModule"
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

// MARK: - Screens

public enum LoginModulePresentations: String, PresentationProviderApis {
    case account
    case signIn
    case signUp
    case forgotPassword

    public static let moduleIdentifier: ModuleIdentifier = .login
}

// MARK: - Namespace

extension ModuleProvidersNameSpace {
    public enum Login {
        public typealias Screens = LoginModulePresentations
    }
}
