import CachingModule
import Foundation
import ModuleKit
import NetworkingModule

/// Public entry point of TelecomModule.
public enum TelecomModule: ModuleKitModule {
    public static let descriptor = ModuleDescriptor(
        id: .telecom,
        displayName: "Mobile",
        summary: "Your line: balance, plans, top-ups and usage.",
        systemImage: "antenna.radiowaves.left.and.right",
        placement: .tab,
        order: 30,
        featureFlags: [.telecomUsageInsights]
    )

    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider] {
        makeProviders(resolver: resolver, cache: DiskCacheStore(namespace: "TelecomModule"), networkLatency: .milliseconds(350))
    }

    /// Same as `makeProviders(resolver:)` with custom infrastructure (tests, runners).
    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver, cache: any CacheStore, networkLatency: Duration) -> [any ModuleKitProvider] {
        let dependencies = TelecomDependencies(resolver: resolver, cache: cache, networkLatency: networkLatency)
        return [
            TelecomModuleKitLogicProviderImpl(dependencies: dependencies),
            TelecomModulePresentationProvider(dependencies: dependencies),
            TelecomModuleWidgetProvider(dependencies: dependencies),
            TelecomModuleSearchProvider(dependencies: dependencies),
            TelecomModuleLifecycleProvider(dependencies: dependencies),
        ]
    }
}

struct TelecomDependencies: Sendable {
    let resolver: any ModuleKitResolver
    let service: TelecomService

    init(resolver: any ModuleKitResolver, cache: any CacheStore, networkLatency: Duration) {
        let server = StubTransport(latency: networkLatency)
        TelecomBackend.install(on: server)
        let client = APIClient(baseURL: URL(string: "https://telecom.api.appmodulekit.dev")!, transport: server)
        self.resolver = resolver
        self.service = TelecomService(client: client, cache: cache)
    }

    var useCases: TelecomUseCases {
        TelecomUseCases(service: service, resolver: resolver)
    }
}
