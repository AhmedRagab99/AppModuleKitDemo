import Foundation
import ModuleKit

// One use case per operation, as in the spec's `AddToCartUseCase.addToCart(using:)`.
// Each reads its input from `additionalData` and is called by the logic provider (for
// other modules) and by the cart's own screens.

typealias CartKeys = CartModuleLogicProviders.DataKeys

struct AddToCartUseCase: Sendable {
    let repository: CartRepository
    let resolver: any ModuleKitResolver

    func addToCart(using data: ModuleKitAdditionalData) async throws -> AddToCartModuleModel {
        let item = try data.value(for: CartKeys.item, as: CartItemModel.self)
        guard item.quantity > 0 else { throw ModuleKitError.failure("Quantity must be at least 1.") }

        // Login logic is used here like in every module: the cart belongs to the signed-in user.
        let session = await resolver.login.currentSession()
        await repository.setOwner(session.user?.id)

        let added = await repository.add(item)
        let cart = await repository.summary()
        CartEvents.didChange(cart, resolver: resolver)
        resolver.track("cart.itemAdded", parameters: ["itemID": item.id, "source": item.source.rawValue])
        return AddToCartModuleModel(addedItem: added, cart: cart, message: "Added \(item.title) to your cart.")
    }
}

/// Products to suggest under the cart, from ECommerceModule's `featuredProducts` logic.
/// Cart runs ECommerce's code through ModuleKit with its own mirror of the contract
/// (`Consumed/ECommerceContract.swift`); it never imports ECommerceModule.
struct RecommendationsUseCase: Sendable {
    let repository: CartRepository
    let resolver: any ModuleKitResolver

    /// Featured products that are not in the cart yet. Empty when the shop is not registered.
    func recommendations(limit: Int = 3) async -> [ECommerceProductModel] {
        let shop = resolver.logic(ECommerceModuleLogicProviders.self)
        guard shop.isAvailable,
              let featured = try? await shop.execute(.featuredProducts, as: [ECommerceProductModel].self)
        else { return [] }
        let inCart = Set(await repository.summary().items.map(\.id))
        return Array(featured.filter { !inCart.contains($0.id) }.prefix(limit))
    }

    /// Adds a recommended product as a shop item, the way ECommerce's product screen does.
    func add(_ product: ECommerceProductModel) async throws -> AddToCartModuleModel {
        let item = CartItemModel(
            id: product.id,
            source: .eCommerce,
            title: product.name,
            subtitle: product.brand,
            unitPrice: product.price,
            systemImage: product.systemImage
        )
        return try await AddToCartUseCase(repository: repository, resolver: resolver).addToCart(using: [CartKeys.item: item])
    }
}

struct RemoveItemsUseCase: Sendable {
    let repository: CartRepository
    let resolver: any ModuleKitResolver

    func removeItems(using data: ModuleKitAdditionalData) async throws -> String {
        let ids = try data.value(for: CartKeys.itemIDs, as: [String].self)
        let removed = await repository.remove(ids: ids)
        CartEvents.didChange(await repository.summary(), resolver: resolver)
        return removed == 1 ? "Removed 1 item." : "Removed \(removed) items."
    }
}

struct FetchCartUseCase: Sendable {
    let repository: CartRepository

    func fetchCart() async -> CartSummaryModel {
        await repository.summary()
    }
}

struct UpdateQuantityUseCase: Sendable {
    let repository: CartRepository
    let resolver: any ModuleKitResolver

    func updateQuantity(using data: ModuleKitAdditionalData) async throws -> CartSummaryModel {
        try await repository.updateQuantity(
            id: data.value(for: CartKeys.itemID),
            quantity: data.value(for: CartKeys.quantity)
        )
        let cart = await repository.summary()
        CartEvents.didChange(cart, resolver: resolver)
        return cart
    }
}

struct ClearCartUseCase: Sendable {
    let repository: CartRepository
    let resolver: any ModuleKitResolver

    func clearCart() async -> CartSummaryModel {
        await repository.clear()
        let cart = await repository.summary()
        CartEvents.didChange(cart, resolver: resolver)
        return cart
    }
}

enum CartEvents {
    static func didChange(_ cart: CartSummaryModel, resolver: any ModuleKitResolver) {
        resolver.broadcast(.cartDidChange, payload: [
            "itemCount": String(cart.itemCount),
            "total": "\(cart.total)",
        ])
    }
}
