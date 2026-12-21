import CachingModule
import Foundation
import ModuleKit
import NetworkingModule

/// Public entry point of ECommerceModule.
public enum ECommerceModule: ModuleKitModule {
    public static let descriptor = ModuleDescriptor(
        id: .eCommerce,
        displayName: "Shop",
        summary: "Catalog, product details, search and wishlist.",
        systemImage: "bag",
        placement: .tab,
        order: 10,
        featureFlags: [.eCommerceWishlist]
    )

    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider] {
        makeProviders(resolver: resolver, cache: DiskCacheStore(namespace: "ECommerceModule"), networkLatency: .milliseconds(350))
    }

    /// Same as `makeProviders(resolver:)` with custom infrastructure (tests, runner).
    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver, cache: any CacheStore, networkLatency: Duration) -> [any ModuleKitProvider] {
        let dependencies = ECommerceDependencies(resolver: resolver, cache: cache, networkLatency: networkLatency)
        return [
            ECommerceModuleKitLogicProviderImpl(dependencies: dependencies),
            ECommerceModulePresentationProvider(dependencies: dependencies),
            ECommerceModuleWidgetProvider(dependencies: dependencies),
            ECommerceModuleSearchProvider(dependencies: dependencies),
            ECommerceModuleLifecycleProvider(dependencies: dependencies),
        ]
    }
}

struct ECommerceDependencies: Sendable {
    let resolver: any ModuleKitResolver
    let catalog: ECommerceCatalog

    init(resolver: any ModuleKitResolver, cache: any CacheStore, networkLatency: Duration) {
        let server = StubTransport(latency: networkLatency)
        ECommerceBackend.install(on: server)

        // Browsing works signed out; when LoginModule has a session its token personalizes results.
        let personalization = ClosureInterceptor { request in
            var request = request
            if let token = try? await resolver.login.accessToken() {
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            }
            return request
        }
        let client = APIClient(
            baseURL: URL(string: "https://shop.api.appmodulekit.dev")!,
            transport: server,
            interceptors: [personalization]
        )
        self.resolver = resolver
        self.catalog = ECommerceCatalog(client: client, cache: cache)
    }

    var cart: ModuleKitLogicClient<CartModuleLogicProviders> {
        resolver.logic(CartModuleLogicProviders.self)
    }
}
