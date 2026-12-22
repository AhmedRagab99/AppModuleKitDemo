import CachingModule
import Foundation
import ModuleKit
import Testing
@testable import LoginModule

@Suite("LoginModule logic")
@MainActor
struct LoginModuleTests {
    /// Registers LoginModule with an in-memory configuration and returns a resolver
    /// attributed to another module, exactly how Cart would see Login.
    private func makeConsumer() async throws -> any ModuleKitResolver {
        let registry = ModuleRegistry()
        let providers = LoginModule.makeProviders(resolver: registry.resolver(for: .login), configuration: .inMemory)
        try await registry.registerModule(LoginModule.descriptor, for: providers)
        return registry.resolver(for: "CartModule")
    }

    private func run<Model: Decodable>(_ consumer: any ModuleKitResolver, _ operation: String, as type: Model.Type) async throws -> Model {
        try await consumer.execute(module: "LoginModule", operation: operation).decode(Model.self)
    }

    private func signIn(_ consumer: any ModuleKitResolver, password: String = LoginModule.demoCredentials.password) async throws -> LoginSessionModel {
        try await consumer.execute(module: "LoginModule", operation: "signIn", payload: [
            "email": LoginModule.demoCredentials.email,
            "password": password,
        ]).decode(LoginSessionModel.self)
    }

    @Test("Signed out by default; token access is refused")
    func signedOutByDefault() async throws {
        let consumer = try await makeConsumer()
        #expect(try await run(consumer, "isAuthenticated", as: Bool.self) == false)
        await #expect(throws: ModuleKitError.unauthenticated) {
            _ = try await run(consumer, "accessToken", as: String.self)
        }
    }

    @Test("Another module signs in through execute and reads the session")
    func signInThroughExecute() async throws {
        let consumer = try await makeConsumer()
        let session = try await signIn(consumer)

        #expect(session.isAuthenticated)
        #expect(try await run(consumer, "currentUser", as: LoginUserModel.self).fullName == "Alex Morgan")
        #expect(try await run(consumer, "accessToken", as: String.self).hasPrefix("token-"))
    }

    @Test("An unknown operation fails with its name")
    func unknownOperation() async throws {
        let consumer = try await makeConsumer()
        await #expect(throws: ModuleKitError.unknownOperation(module: "LoginModule", operation: "deleteAccount")) {
            _ = try await consumer.execute(module: "LoginModule", operation: "deleteAccount")
        }
    }

    @Test("Wrong credentials surface the server message")
    func wrongPassword() async throws {
        let consumer = try await makeConsumer()
        await #expect(throws: (any Error).self) {
            _ = try await signIn(consumer, password: "nope")
        }
        #expect(try await run(consumer, "isAuthenticated", as: Bool.self) == false)
    }

    @Test("Sign up and sign out through execute")
    func signUpAndOut() async throws {
        let consumer = try await makeConsumer()

        let session = try await consumer.execute(module: "LoginModule", operation: "signUp", payload: [
            "fullName": "Grace Hopper",
            "email": "grace@navy.mil",
            "password": "cobol-1959",
        ]).decode(LoginSessionModel.self)
        #expect(session.user?.firstName == "Grace")
        #expect(try await run(consumer, "isAuthenticated", as: Bool.self))

        #expect(try await run(consumer, "signOut", as: Bool.self))
        #expect(try await run(consumer, "currentSession", as: LoginSessionModel.self) == .signedOut)
    }

    @Test("A sign-in that finishes while the session is still loading is kept")
    func signInDuringFirstLoad() async throws {
        let registry = ModuleRegistry()
        let configuration = LoginModuleConfiguration(cache: SlowFirstReadCache(delaying: "session", by: .milliseconds(100)), networkLatency: .zero)
        try await registry.registerModule(LoginModule.descriptor, for: LoginModule.makeProviders(resolver: registry.resolver(for: .login), configuration: configuration))
        let consumer = registry.resolver(for: "CartModule")

        // A module asks for the session at launch; the read from disk is slow.
        async let firstRead = run(consumer, "currentSession", as: LoginSessionModel.self)
        try await Task.sleep(for: .milliseconds(20))
        // Meanwhile the user signs in.
        _ = try await signIn(consumer)
        _ = try await firstRead

        #expect(try await run(consumer, "isAuthenticated", as: Bool.self))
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
