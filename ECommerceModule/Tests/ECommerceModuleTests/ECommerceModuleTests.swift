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

    @Test("Featured products and details through execute, without LoginModule")
    func featuredAndDetails() async throws {
        let caller = try await makeRegistry().resolver(for: "AppModule")

        let featured = try await caller.execute(module: "ECommerceModule", operation: "featuredProducts").decode([ECommerceProductModel].self)
        #expect(featured.count == 4)
        #expect(featured.allSatisfy { $0.isFeatured })

        let product = try await caller.execute(module: "ECommerceModule", operation: "productDetails", payload: ["productID": "p-301"])
            .decode(ECommerceProductModel.self)
        #expect(product.name == "Ultrabook 14")

        await #expect(throws: (any Error).self) {
            _ = try await caller.execute(module: "ECommerceModule", operation: "productDetails", payload: ["productID": "missing"])
        }
        await #expect(throws: ModuleKitError.unknownOperation(module: "ECommerceModule", operation: "bestSellers")) {
            _ = try await caller.execute(module: "ECommerceModule", operation: "bestSellers")
        }
    }

    @Test("Search matches names, brands and categories")
    func search() async throws {
        let resolver = try await makeRegistry().rootResolver
        let audio = try await resolver.execute(module: "ECommerceModule", operation: "searchProducts", payload: ["query": "audio"])
            .decode([ECommerceProductModel].self)
        let thread = try await resolver.execute(module: "ECommerceModule", operation: "searchProducts", payload: ["query": "thread"])
            .decode([ECommerceProductModel].self)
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
