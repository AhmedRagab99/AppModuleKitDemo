import ModuleKit
import SwiftUI

/// Stands in for LoginModule in the runner. It is registered under `"LoginModule"`, the
/// owner of the Login contract, so every call ECommerceModule makes through its mirror of
/// that contract lands here.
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
        let store = MockSessionStore(resolver: resolver)
        return [MockLoginLogic(store: store), MockLoginJourneys(store: store)]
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
    private let resolver: any ModuleKitResolver

    init(resolver: any ModuleKitResolver) {
        self.resolver = resolver
    }

    func signIn() -> LoginSessionModel {
        session = LoginSessionModel(user: Self.shopper, accessToken: "mock-token", expiresAt: Date().addingTimeInterval(3_600))
        resolver.broadcast(.sessionDidChange, payload: ["isAuthenticated": "true", "userID": Self.shopper.id])
        return session
    }

    func signOut() {
        session = .signedOut
        resolver.broadcast(.sessionDidChange, payload: ["isAuthenticated": "false"])
    }
}

/// The Login contract, implemented with canned data.
struct MockLoginLogic: ModuleKitLogicProvider {
    let store: MockSessionStore

    func execute(
        for providers: [LoginModuleLogicProviders],
        using additionalData: ModuleKitAdditionalData
    ) async throws -> ModuleKitLogicResult<LoginModuleLogicProviders> {
        var result = ModuleKitLogicResult<LoginModuleLogicProviders>()
        for provider in providers {
            let session = await store.session
            switch provider {
            case .currentSession:
                result[provider] = session
            case .isAuthenticated:
                result[provider] = session.isAuthenticated
            case .currentUser:
                guard let user = session.user else { throw ModuleKitError.unauthenticated }
                result[provider] = user
            case .accessToken:
                guard let token = session.accessToken else { throw ModuleKitError.unauthenticated }
                result[provider] = token
            case .signIn:
                result[provider] = await store.signIn()
            case .signOut:
                await store.signOut()
                result[provider] = true
            }
        }
        return result
    }
}

/// The Login sign-in journey, as a one-tap screen.
struct MockLoginJourneys: ModuleKitJourneyProvider {
    let store: MockSessionStore

    @MainActor
    func makeJourney(
        _ journey: LoginModuleJourneys,
        using additionalData: ModuleKitAdditionalData,
        completion: @escaping @MainActor (ModuleKitJourneyOutcome) -> Void
    ) -> AnyView {
        let reason = additionalData.optionalValue(for: LoginModuleJourneys.DataKeys.reason, as: String.self)
        return AnyView(MockSignInView(reason: reason, store: store, completion: completion))
    }
}

private struct MockSignInView: View {
    let reason: String?
    let store: MockSessionStore
    let completion: @MainActor (ModuleKitJourneyOutcome) -> Void

    var body: some View {
        Form {
            Section {
                Text(reason ?? "Sign in to continue.")
            } footer: {
                Text("Runner mock of LoginModuleJourneys.signIn. The real LoginModule is not in this project.")
            }
            Section {
                Button("Sign in as \(MockSessionStore.shopper.fullName)") {
                    Task {
                        let session = await store.signIn()
                        completion(.completed(session))
                    }
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Mock sign in")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { completion(.cancelled) }
            }
        }
    }
}
