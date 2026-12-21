import CachingModule
import Foundation
import ModuleKit
import NetworkingModule

/// Public entry point of LoginModule. Callers only need this type:
/// ```swift
/// try await registry.registerModule(LoginModule.self)
/// ```
public enum LoginModule: ModuleKitModule {
    public static let descriptor = ModuleDescriptor(
        id: .login,
        displayName: "Account",
        summary: "Sign in, sign up and the session every module relies on.",
        systemImage: "person.crop.circle",
        placement: .launcher,
        order: 60
    )

    /// Account that always works against the demo backend.
    public static let demoCredentials = (email: LoginBackend.demoEmail, password: LoginBackend.demoPassword)

    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider] {
        makeProviders(resolver: resolver, configuration: .live)
    }

    /// Same as `makeProviders(resolver:)` with a custom configuration (tests, runners).
    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver, configuration: LoginModuleConfiguration) -> [any ModuleKitProvider] {
        let dependencies = LoginDependencies(resolver: resolver, configuration: configuration)
        return [
            LoginModuleKitLogicProviderImpl(useCases: dependencies.useCases),
            LoginModulePresentationProvider(dependencies: dependencies),
            LoginModuleJourneyProvider(dependencies: dependencies),
        ]
    }
}

/// Infrastructure choices for the module.
public struct LoginModuleConfiguration: Sendable {
    public var cache: any CacheStore
    public var networkLatency: Duration

    public init(cache: any CacheStore, networkLatency: Duration) {
        self.cache = cache
        self.networkLatency = networkLatency
    }

    /// Session persisted on disk, realistic latency.
    public static var live: LoginModuleConfiguration {
        LoginModuleConfiguration(cache: DiskCacheStore(namespace: "LoginModule"), networkLatency: .milliseconds(400))
    }

    /// Nothing persisted, no latency.
    public static var inMemory: LoginModuleConfiguration {
        LoginModuleConfiguration(cache: InMemoryCacheStore(), networkLatency: .zero)
    }
}

/// Everything the module's providers and screens share.
struct LoginDependencies: Sendable {
    let resolver: any ModuleKitResolver
    let useCases: LoginUseCases

    init(resolver: any ModuleKitResolver, configuration: LoginModuleConfiguration) {
        let server = StubTransport(latency: configuration.networkLatency)
        LoginBackend.install(on: server)
        let client = APIClient(baseURL: URL(string: "https://login.api.appmodulekit.dev")!, transport: server)
        let service = LoginService(client: client, cache: configuration.cache)
        self.resolver = resolver
        self.useCases = LoginUseCases(service: service, resolver: resolver)
    }
}
