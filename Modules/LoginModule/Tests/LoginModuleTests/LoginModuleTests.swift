import CachingModule
import Foundation
import ModuleKit
import Testing
@testable import LoginModule

@Suite("LoginModule logic")
@MainActor
struct LoginModuleTests {
    /// Registers LoginModule with an in-memory configuration and returns a resolver
    /// attributed to another module, exactly how Cart or Payment would see Login.
    private func makeConsumer() async throws -> any ModuleKitResolver {
        let registry = ModuleRegistry()
        let providers = LoginModule.makeProviders(resolver: registry.resolver(for: .login), configuration: .inMemory)
        try await registry.registerModule(LoginModule.descriptor, for: providers)
        return registry.resolver(for: "CartModule")
    }

    @Test("Signed out by default; token access is refused")
    func signedOutByDefault() async throws {
        let consumer = try await makeConsumer()
        #expect(await consumer.login.isAuthenticated() == false)
        await #expect(throws: ModuleKitError.unauthenticated) {
            _ = try await consumer.login.accessToken()
        }
    }

    @Test("Another module signs in through the contract and reads the session")
    func signInThroughContract() async throws {
        let consumer = try await makeConsumer()
        let session: LoginSessionModel = try await consumer.login.execute(.signIn, using: [
            LoginModuleLogicProviders.DataKeys.email: LoginModule.demoCredentials.email,
            LoginModuleLogicProviders.DataKeys.password: LoginModule.demoCredentials.password,
        ])

        #expect(session.isAuthenticated)
        #expect(try await consumer.login.currentUser().fullName == "Alex Morgan")
        #expect(try await consumer.login.accessToken().hasPrefix("token-"))
    }

    @Test("Wrong credentials surface the server message")
    func wrongPassword() async throws {
        let consumer = try await makeConsumer()
        await #expect(throws: (any Error).self) {
            _ = try await consumer.login.execute(.signIn, using: [
                LoginModuleLogicProviders.DataKeys.email: LoginModule.demoCredentials.email,
                LoginModuleLogicProviders.DataKeys.password: "nope",
            ], as: LoginSessionModel.self)
        }
        #expect(await consumer.login.isAuthenticated() == false)
    }

    @Test("Sign up, sign out and the sessionDidChange broadcast")
    func signUpAndOut() async throws {
        let consumer = try await makeConsumer()
        let events = consumer.events(.sessionDidChange)
        var iterator = events.makeAsyncIterator()

        let session: LoginSessionModel = try await consumer.login.execute(.signUp, using: [
            LoginModuleLogicProviders.DataKeys.fullName: "Grace Hopper",
            LoginModuleLogicProviders.DataKeys.email: "grace@navy.mil",
            LoginModuleLogicProviders.DataKeys.password: "cobol-1959",
        ])
        #expect(session.user?.firstName == "Grace")
        #expect(await iterator.next()?.payload["isAuthenticated"] == "true")

        let signedOut: Bool = try await consumer.login.execute(.signOut)
        #expect(signedOut)
        #expect(await iterator.next()?.payload["isAuthenticated"] == "false")
        #expect(await consumer.login.currentSession() == .signedOut)
    }

    @Test("A sign-in that finishes while the session is still loading is kept")
    func signInDuringFirstLoad() async throws {
        let registry = ModuleRegistry()
        let configuration = LoginModuleConfiguration(cache: SlowFirstReadCache(delaying: "session", by: .milliseconds(100)), networkLatency: .zero)
        try await registry.registerModule(LoginModule.descriptor, for: LoginModule.makeProviders(resolver: registry.resolver(for: .login), configuration: configuration))
        let consumer = registry.resolver(for: "CartModule")

        // A module asks for the session at launch; the read from disk is slow.
        async let firstRead = consumer.login.currentSession()
        try await Task.sleep(for: .milliseconds(20))
        // Meanwhile the user signs in.
        _ = try await consumer.login.execute(.signIn, using: [
            LoginModuleLogicProviders.DataKeys.email: LoginModule.demoCredentials.email,
            LoginModuleLogicProviders.DataKeys.password: LoginModule.demoCredentials.password,
        ], as: LoginSessionModel.self)
        _ = await firstRead

        #expect(await consumer.login.isAuthenticated())
    }
}

/// A cache whose first read of one key returns a snapshot late, like a slow disk read
/// that started before a write and finished after it.
private actor SlowFirstReadCache: CacheStore {
    private let base = InMemoryCacheStore()
    private var delayedKey: String?
    private let delay: Duration

    init(delaying key: String, by delay: Duration) {
        self.delayedKey = key
        self.delay = delay
    }

    func value<Value: Codable & Sendable>(forKey key: String, as type: Value.Type) async -> Value? {
        let snapshot = await base.value(forKey: key, as: type)
        if key == delayedKey {
            delayedKey = nil
            try? await Task.sleep(for: delay)
        }
        return snapshot
    }

    func setValue<Value: Codable & Sendable>(_ value: Value, forKey key: String, expiresIn lifetime: TimeInterval?) async {
        await base.setValue(value, forKey: key, expiresIn: lifetime)
    }

    func removeValue(forKey key: String) async {
        await base.removeValue(forKey: key)
    }

    func removeAll() async {
        await base.removeAll()
    }
}
