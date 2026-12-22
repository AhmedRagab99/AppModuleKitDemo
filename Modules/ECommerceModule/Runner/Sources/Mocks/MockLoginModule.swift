import ModuleKit
import SwiftUI

/// Stands in for LoginModule in the runner. It is registered under `"LoginModule"`, so every
/// `resolver.execute(module: "LoginModule", ...)` ECommerceModule makes lands here.
enum MockLoginModule: ModuleKitModule {
    static let descriptor = ModuleDescriptor(
        id: .login,
        displayName: "Mock Login",
        summary: "Runner mock: one fake shopper, no network.",
        systemImage: "person.crop.circle.badge.questionmark",
        placement: .hidden
    )

    @MainActor
    static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider] {
        [MockLoginLogic(store: MockSessionStore())]
    }
}

actor MockSessionStore {
    static let shopper = LoginUserModel(
        id: "mock-user",
        fullName: "Riley Mock",
        email: "riley@mock.dev",
        phoneNumber: "+1 555 0100",
        deliveryAddress: "42 Mock Street",
        memberSince: Date(timeIntervalSince1970: 1_700_000_000)
    )

    private(set) var session: LoginSessionModel = .signedOut

    func signIn() -> LoginSessionModel {
        session = LoginSessionModel(user: Self.shopper, accessToken: "mock-token", expiresAt: Date().addingTimeInterval(3_600))
        return session
    }

    func signOut() {
        session = .signedOut
    }
}

/// Login's logic, answered with canned data and the same operation names and JSON fields as LoginModule.
struct MockLoginLogic: ModuleKitLogicContract {
    let store: MockSessionStore

    func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse {
        let session = await store.session
        let model: any Encodable
        switch operation {
        case "currentSession":
            model = session
        case "isAuthenticated":
            model = session.isAuthenticated
        case "currentUser":
            guard let user = session.user else { throw ModuleKitError.unauthenticated }
            model = user
        case "accessToken":
            guard let token = session.accessToken else { throw ModuleKitError.unauthenticated }
            model = token
        case "signIn":
            model = await store.signIn()
        case "signOut":
            await store.signOut()
            model = true
        default:
            throw ModuleKitError.unknownOperation(module: module, operation: operation)
        }
        return try ModuleKitLogicResponse(module: module, model: model)
    }
}
