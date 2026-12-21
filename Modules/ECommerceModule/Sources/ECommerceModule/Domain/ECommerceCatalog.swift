import CachingModule
import Foundation
import ModuleKit
import NetworkingModule

/// Products (cached for 10 minutes) and the per-user wishlist.
actor ECommerceCatalog {
    private let client: APIClient
    private let cache: any CacheStore
    /// Wishlists loaded so far, by user ID. The cache keeps them across launches.
    private var wishlists: [String: [String]] = [:]

    init(client: APIClient, cache: any CacheStore) {
        self.client = client
        self.cache = cache
    }

    func products() async throws -> [ECommerceProductModel] {
        let client = client
        return try await cache.value(forKey: "products", expiresIn: 600) {
            try await client.send(Endpoint<[ECommerceProductModel]>(path: "/products"))
        }
    }

    func featured() async throws -> [ECommerceProductModel] {
        try await products().filter(\.isFeatured)
    }

    func product(id: String) async throws -> ECommerceProductModel {
        if let cached = try? await products().first(where: { $0.id == id }) {
            return cached
        }
        return try await client.send(Endpoint<ECommerceProductModel>(path: "/products/\(id)"))
    }

    func search(_ query: String) async throws -> [ECommerceProductModel] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return try await client.send(Endpoint<[ECommerceProductModel]>(path: "/products/search", query: ["q": trimmed]))
    }

    // MARK: Wishlist (stored per signed-in user)

    func wishlist(userID: String) async -> [String] {
        if let ids = wishlists[userID] { return ids }
        let stored = await cache.value(forKey: "wishlist-\(userID)", as: [String].self) ?? []
        // Another toggle may have changed the list while this call waited for the cache.
        if let ids = wishlists[userID] { return ids }
        wishlists[userID] = stored
        return stored
    }

    /// Returns `true` when the product is now in the wishlist.
    func toggleWishlist(productID: String, userID: String) async -> Bool {
        var ids = await wishlist(userID: userID)
        let added: Bool
        if let index = ids.firstIndex(of: productID) {
            ids.remove(at: index)
            added = false
        } else {
            ids.append(productID)
            added = true
        }
        // Memory first, before suspending, so a second quick toggle builds on this one.
        wishlists[userID] = ids
        await cache.setValue(ids, forKey: "wishlist-\(userID)")
        return added
    }

    /// Forgets in-memory state after the user clears cached data.
    func reset() {
        wishlists.removeAll()
    }

    func clearCachedProducts() async {
        await cache.removeValue(forKey: "products")
    }
}
