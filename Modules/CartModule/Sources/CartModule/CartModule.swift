import CachingModule
import Foundation
import ModuleKit

/// Public entry point of CartModule.
public enum CartModule: ModuleKitModule {
    public static let descriptor = ModuleDescriptor(
        id: .cart,
        displayName: "Cart",
        summary: "One cart that the shop fills and checkout empties.",
        systemImage: "cart",
        placement: .tab,
        order: 40,
        featureFlags: [.cartExpressCheckout]
    )

    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider] {
        makeProviders(resolver: resolver, cache: DiskCacheStore(namespace: "CartModule"))
    }

    /// Same as `makeProviders(resolver:)` with a custom cache (tests, runners).
    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver, cache: any CacheStore) -> [any ModuleKitProvider] {
        let dependencies = CartDependencies(resolver: resolver, repository: CartRepository(cache: cache))
        return [
            CartLogic(dependencies: dependencies),
            CartModulePresentationProvider(dependencies: dependencies),
            CartModuleWidgetProvider(dependencies: dependencies),
        ]
    }
}

struct CartDependencies: Sendable {
    let resolver: any ModuleKitResolver
    let repository: CartRepository

    var addToCart: AddToCartUseCase { AddToCartUseCase(repository: repository, resolver: resolver) }
    var removeItems: RemoveItemsUseCase { RemoveItemsUseCase(repository: repository, resolver: resolver) }
    var fetchCart: FetchCartUseCase { FetchCartUseCase(repository: repository) }
    var updateQuantity: UpdateQuantityUseCase { UpdateQuantityUseCase(repository: repository, resolver: resolver) }
    var clearCart: ClearCartUseCase { ClearCartUseCase(repository: repository, resolver: resolver) }
    var recommendations: RecommendationsUseCase { RecommendationsUseCase(repository: repository, resolver: resolver) }
    var shopDetails: ShopDetailsUseCase { ShopDetailsUseCase(resolver: resolver) }
    var appInfo: AppInfoUseCase { AppInfoUseCase(resolver: resolver) }
}
