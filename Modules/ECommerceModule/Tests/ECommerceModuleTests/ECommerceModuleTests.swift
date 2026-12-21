import CachingModule
import Foundation
import ModuleKit
import Testing
@testable import ECommerceModule

@Suite("ECommerceModule")
@MainActor
struct ECommerceModuleTests {
    /// ECommerce registered alone: no Login, no Cart. Browsing must still work.
    private func makeRegistry() async throws -> ModuleRegistry {
        let registry = ModuleRegistry()
        let providers = ECommerceModule.makeProviders(resolver: registry.resolver(for: .eCommerce), cache: InMemoryCacheStore(), networkLatency: .zero)
        try await registry.registerModule(ECommerceModule.descriptor, for: providers)
        return registry
    }

    @Test("Featured products and details through the contract, without LoginModule")
    func featuredAndDetails() async throws {
        let shop = try await makeRegistry().resolver(for: "AppModule").logic(ECommerceModuleLogicProviders.self)

        let featured: [ECommerceProductModel] = try await shop.execute(.featuredProducts)
        #expect(featured.count == 4)
        #expect(featured.allSatisfy { $0.isFeatured })

        let product: ECommerceProductModel = try await shop.execute(.productDetails, using: [ECommerceKeys.productID: "p-301"])
        #expect(product.name == "Ultrabook 14")

        await #expect(throws: (any Error).self) {
            _ = try await shop.execute(.productDetails, using: [ECommerceKeys.productID: "missing"], as: ECommerceProductModel.self)
        }
    }

    @Test("Search matches names, brands and categories")
    func search() async throws {
        let shop = try await makeRegistry().rootResolver.logic(ECommerceModuleLogicProviders.self)
        let audio: [ECommerceProductModel] = try await shop.execute(.searchProducts, using: [ECommerceKeys.query: "audio"])
        let thread: [ECommerceProductModel] = try await shop.execute(.searchProducts, using: [ECommerceKeys.query: "thread"])
        #expect(audio.map(\.id) == ["p-101", "p-102"])
        #expect(thread.count == 3)
    }

    @Test("Products take part in the app-wide search with a destination")
    func globalSearch() async throws {
        let registry = try await makeRegistry()
        let results = await registry.rootResolver.search("keyboard")
        let hit = try #require(results.first)
        #expect(hit.module == .eCommerce)
        #expect(hit.destination == ModuleKitDestination(ECommerceModulePresentations.productDetail(productID: "p-302")))
    }

    @Test("Deep links map to screens")
    func deepLinks() async throws {
        let resolver = try await makeRegistry().rootResolver
        #expect(resolver.destination(for: ModuleKitDeepLink.url("ecommerce", "product", "p-101")) == ModuleKitDestination(ECommerceModulePresentations.productDetail(productID: "p-101")))
        #expect(resolver.destination(for: ModuleKitDeepLink.url("ecommerce")) == ModuleKitDestination(ECommerceModulePresentations.catalog))
    }

    @Test("The wishlist is stored per user")
    func wishlist() async throws {
        let dependencies = ECommerceDependencies(resolver: ModuleRegistry().rootResolver, cache: InMemoryCacheStore(), networkLatency: .zero)
        #expect(await dependencies.catalog.toggleWishlist(productID: "p-101", userID: "a"))
        #expect(await dependencies.catalog.wishlist(userID: "a") == ["p-101"])
        #expect(await dependencies.catalog.wishlist(userID: "b").isEmpty)
        #expect(await dependencies.catalog.toggleWishlist(productID: "p-101", userID: "a") == false)
    }
}
