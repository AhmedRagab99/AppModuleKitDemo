import Foundation
import ModuleKit

// One use case per operation, called by `CartLogic` (for other modules) and by the cart's
// own screens. `CartLogic` has already decoded the inputs from the JSON payload.

struct AddToCartUseCase: Sendable {
    let repository: CartRepository
    let resolver: any ModuleKitResolver

    func addToCart(_ item: CartItemModel) async throws -> AddToCartModuleModel {
        guard item.quantity > 0 else { throw ModuleKitError.failure("Quantity must be at least 1.") }

        // Login's logic, run by name: the cart belongs to the signed-in user.
        let session = (try? await resolver.execute(module: "LoginModule", operation: "currentSession")
            .decode(LoginSessionModel.self)) ?? .signedOut
        await repository.setOwner(session.user?.id)

        let added = await repository.add(item)
        let cart = await repository.summary()
        resolver.track("cart.itemAdded", parameters: ["itemID": item.id, "source": item.source.rawValue])
        return AddToCartModuleModel(addedItem: added, cart: cart, message: "Added \(item.title) to your cart.")
    }
}

/// Products to suggest under the cart, from ECommerceModule's `featuredProducts` logic.
/// Cart runs it by name through ModuleKit and reads the JSON as its own product model
/// (`ShopProduct.swift`); it never imports ECommerceModule.
struct RecommendationsUseCase: Sendable {
    let repository: CartRepository
    let resolver: any ModuleKitResolver

    /// Featured products that are not in the cart yet, with the module that answered.
    /// `nil` when the shop is not registered.
    func recommendations(limit: Int = 3) async -> FromModule<[ECommerceProductModel]>? {
        guard let featured = try? await resolver.execute(module: "ECommerceModule", operation: "featuredProducts")
            .decodeFromModule([ECommerceProductModel].self) else { return nil }
        let inCart = Set(await repository.summary().items.map(\.id))
        return FromModule(module: featured.module, model: Array(featured.model.filter { !inCart.contains($0.id) }.prefix(limit)))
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
        return try await AddToCartUseCase(repository: repository, resolver: resolver).addToCart(item)
    }
}

/// The shop's details (category, rating) of the shop items in the cart, keyed by item id,
/// from ECommerceModule's `productDetails` logic: one call per item, run together. Items the
/// shop cannot describe are left out; `nil` when it described none (or is not registered).
struct ShopDetailsUseCase: Sendable {
    let resolver: any ModuleKitResolver

    func details(for items: [CartItemModel]) async -> FromModule<[String: ECommerceProductModel]>? {
        let productIDs = Set(items.filter { $0.source == .eCommerce }.map(\.id))
        let resolver = resolver
        return await withTaskGroup(of: FromModule<ECommerceProductModel>?.self) { group in
            for productID in productIDs {
                group.addTask {
                    try? await resolver.execute(module: "ECommerceModule", operation: "productDetails", payload: ["productID": productID])
                        .decodeFromModule(ECommerceProductModel.self)
                }
            }
            var module: String?
            var details: [String: ECommerceProductModel] = [:]
            for await answer in group {
                guard let answer else { continue }
                module = answer.module
                details[answer.model.id] = answer.model
            }
            return module.map { FromModule(module: $0, model: details) }
        }
    }
}

/// The app's name, version and build, from AppModule's `appInfo` logic, with the module that
/// answered. `nil` when the host has no AppModule (tests, runners).
struct AppInfoUseCase: Sendable {
    let resolver: any ModuleKitResolver

    func appInfo() async -> FromModule<AppInfoModel>? {
        try? await resolver.execute(module: "AppModule", operation: "appInfo").decodeFromModule(AppInfoModel.self)
    }
}

struct RemoveItemsUseCase: Sendable {
    let repository: CartRepository
    let resolver: any ModuleKitResolver

    func removeItems(ids: [String]) async -> String {
        let removed = await repository.remove(ids: ids)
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

    func updateQuantity(itemID: String, quantity: Int) async throws -> CartSummaryModel {
        try await repository.updateQuantity(id: itemID, quantity: quantity)
        return await repository.summary()
    }
}

struct ClearCartUseCase: Sendable {
    let repository: CartRepository
    let resolver: any ModuleKitResolver

    func clearCart() async -> CartSummaryModel {
        await repository.clear()
        return await repository.summary()
    }
}
