import CachingModule
import Foundation
import ModuleKit

/// Stores the cart and applies the pricing rules.
actor CartRepository {
    private struct StoredCart: Codable, Sendable {
        var items: [CartItemModel]
        var ownerUserID: String?
    }

    private static let cacheKey = "cart"
    static let currencyCode = "USD"

    private let cache: any CacheStore
    private var cart: StoredCart?

    init(cache: any CacheStore) {
        self.cache = cache
    }

    func summary() async -> CartSummaryModel {
        Self.price(await load())
    }

    /// Adds `item`, merging quantities when the same item (same source and id) is already there.
    func add(_ item: CartItemModel) async -> CartItemModel {
        var cart = await load()
        if let index = cart.items.firstIndex(where: { $0.id == item.id && $0.source == item.source }) {
            cart.items[index].quantity += item.quantity
            await save(cart)
            return cart.items[index]
        }
        cart.items.append(item)
        await save(cart)
        return item
    }

    /// Removes the items with these ids and returns how many were removed.
    func remove(ids: [String]) async -> Int {
        var cart = await load()
        let before = cart.items.count
        cart.items.removeAll { ids.contains($0.id) }
        await save(cart)
        return before - cart.items.count
    }

    func updateQuantity(id: String, quantity: Int) async throws {
        var cart = await load()
        guard let index = cart.items.firstIndex(where: { $0.id == id }) else {
            throw ModuleKitError.failure("This item is no longer in your cart.")
        }
        if quantity <= 0 {
            cart.items.remove(at: index)
        } else {
            cart.items[index].quantity = min(quantity, 99)
        }
        await save(cart)
    }

    func clear() async {
        var cart = await load()
        cart.items.removeAll()
        await save(cart)
    }

    func setOwner(_ userID: String?) async {
        var cart = await load()
        guard cart.ownerUserID != userID else { return }
        cart.ownerUserID = userID
        await save(cart)
    }

    /// Drops the in-memory copy so the next read comes from the cache (after "clear caches").
    func reset() {
        cart = nil
    }

    private func load() async -> StoredCart {
        if let cart { return cart }
        let stored = await cache.value(forKey: Self.cacheKey, as: StoredCart.self) ?? StoredCart(items: [], ownerUserID: nil)
        // The actor ran other calls while this one waited for the cache. If one of them
        // already loaded (and maybe changed) the cart, keep that newer state.
        if let cart { return cart }
        cart = stored
        return stored
    }

    private func save(_ cart: StoredCart) async {
        self.cart = cart
        await cache.setValue(cart, forKey: Self.cacheKey)
    }

    // MARK: Pricing

    /// Food orders pay a flat delivery fee; shop orders ship free from $50. Tax is 8%.
    private static func price(_ cart: StoredCart) -> CartSummaryModel {
        let subtotal = cart.items.reduce(Decimal(0)) { $0 + $1.lineTotal }
        let deliveryFee: Decimal
        if cart.items.isEmpty {
            deliveryFee = 0
        } else if cart.items.contains(where: { $0.source == .foodMarketPlace }) {
            deliveryFee = Decimal(string: "4.99")!
        } else {
            deliveryFee = subtotal >= 50 ? 0 : Decimal(string: "5.99")!
        }
        let tax = rounded(subtotal * Decimal(string: "0.08")!)
        return CartSummaryModel(
            items: cart.items,
            ownerUserID: cart.ownerUserID,
            currencyCode: currencyCode,
            subtotal: subtotal,
            deliveryFee: deliveryFee,
            tax: tax,
            total: subtotal + deliveryFee + tax
        )
    }

    private static func rounded(_ value: Decimal) -> Decimal {
        var input = value
        var output = Decimal()
        NSDecimalRound(&output, &input, 2, .plain)
        return output
    }
}
