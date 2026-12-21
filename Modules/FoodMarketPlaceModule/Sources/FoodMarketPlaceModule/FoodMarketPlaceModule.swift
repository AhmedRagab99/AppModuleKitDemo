import CachingModule
import Foundation
import ModuleKit
import NetworkingModule

/// Public entry point of FoodMarketPlaceModule.
public enum FoodMarketPlaceModule: ModuleKitModule {
    public static let descriptor = ModuleDescriptor(
        id: .foodMarketPlace,
        displayName: "Food",
        summary: "Restaurants, menus and live order tracking.",
        systemImage: "fork.knife",
        placement: .tab,
        order: 20,
        featureFlags: [.foodLiveTracking]
    )

    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider] {
        makeProviders(resolver: resolver, cache: DiskCacheStore(namespace: "FoodMarketPlaceModule"), networkLatency: .milliseconds(350))
    }

    /// Same as `makeProviders(resolver:)` with custom infrastructure (tests, runners).
    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver, cache: any CacheStore, networkLatency: Duration) -> [any ModuleKitProvider] {
        let dependencies = FoodDependencies(resolver: resolver, cache: cache, networkLatency: networkLatency)
        return [
            FoodMarketPlaceModuleKitLogicProviderImpl(dependencies: dependencies),
            FoodMarketPlaceModulePresentationProvider(dependencies: dependencies),
            FoodMarketPlaceModuleWidgetProvider(dependencies: dependencies),
            FoodMarketPlaceModuleSearchProvider(dependencies: dependencies),
            FoodMarketPlaceModuleLifecycleProvider(dependencies: dependencies),
        ]
    }
}

struct FoodDependencies: Sendable {
    let resolver: any ModuleKitResolver
    let service: FoodService

    init(resolver: any ModuleKitResolver, cache: any CacheStore, networkLatency: Duration) {
        let server = StubTransport(latency: networkLatency)
        FoodBackend.install(on: server)
        let session = ClosureInterceptor { request in
            var request = request
            if let token = try? await resolver.login.accessToken() {
                request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            }
            return request
        }
        let client = APIClient(baseURL: URL(string: "https://food.api.appmodulekit.dev")!, transport: server, interceptors: [session])
        self.resolver = resolver
        self.service = FoodService(client: client, cache: cache)
    }

    var cart: ModuleKitLogicClient<CartModuleLogicProviders> {
        resolver.logic(CartModuleLogicProviders.self)
    }
}
