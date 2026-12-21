import Foundation
import ModuleKit

/// CartModule's implementation of `CartModuleLogicProviders` (the spec's
/// `CartModuleKitModuleKitLogicProviderImpl`). PaymentModule, ECommerceModule and
/// FoodMarketPlaceModule call it through ModuleKit without importing CartModule.
struct CartModuleKitLogicProviderImpl: ModuleKitLogicProvider {
    let dependencies: CartDependencies

    func execute(
        for providers: [CartModuleLogicProviders],
        using additionalData: ModuleKitAdditionalData
    ) async throws -> ModuleKitLogicResult<CartModuleLogicProviders> {
        var result = ModuleKitLogicResult<CartModuleLogicProviders>()
        for provider in providers {
            switch provider {
            case .addToCart:
                result[provider] = try await dependencies.addToCart.addToCart(using: additionalData)
            case .removeItems:
                result[provider] = try await dependencies.removeItems.removeItems(using: additionalData)
            case .fetchCart:
                result[provider] = await dependencies.fetchCart.fetchCart()
            case .updateQuantity:
                result[provider] = try await dependencies.updateQuantity.updateQuantity(using: additionalData)
            case .clearCart:
                result[provider] = await dependencies.clearCart.clearCart()
            case .itemCount:
                result[provider] = await dependencies.fetchCart.fetchCart().itemCount
            }
        }
        return result
    }
}

/// Keeps the cart owner in sync with the session and reloads after caches are cleared.
struct CartModuleLifecycleProvider: ModuleKitLifecycleProvider {
    let dependencies: CartDependencies

    func handle(_ event: ModuleKitEvent) async {
        switch event.name {
        case .sessionDidChange:
            let isAuthenticated = event.payload["isAuthenticated"] == "true"
            await dependencies.repository.setOwner(isAuthenticated ? event.payload["userID"] : nil)
        case .cachesDidClear:
            await dependencies.repository.reset()
            CartEvents.didChange(await dependencies.repository.summary(), resolver: dependencies.resolver)
        default:
            break
        }
    }
}
