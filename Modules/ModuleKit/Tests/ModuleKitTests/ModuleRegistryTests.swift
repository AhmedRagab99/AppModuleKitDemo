import Foundation
import Testing
@testable import ModuleKit

@Suite("ModuleRegistry")
struct ModuleRegistryTests {
    // MARK: Logic across modules

    @Test("A module calls another module's logic by name and reads the JSON as its own model")
    func crossModuleLogicCall() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])

        // ECommerce knows only Caller.*: its own models with the fields it reads.
        let shop = registry.resolver(for: Owner.shop)
        let response = try await shop.execute(module: "CartModule", operation: "addToCart", payload: ["item": Caller.CartItem.sample])
        let added = try response.decode(Caller.AddToCartResult.self)

        #expect(response.module == "CartModule")
        #expect(added.message == "Added Headphones")
        #expect(added.cart.items == [.sample])
        #expect(added.cart.total == 99)
    }

    @Test("Operations without input take an empty payload; the owner's own models decode too")
    func operationWithoutInput() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])
        let resolver = registry.rootResolver

        #expect(try await resolver.execute(module: "CartModule", operation: "itemCount").decode(Int.self) == 1)
        #expect(try await resolver.execute(module: "CartModule", operation: "fetchCart").decode(Owner.CartSummary.self) == .empty)
    }

    @Test("The response is JSON: { module, responseModel }")
    func responseIsCodable() throws {
        let response = try ModuleKitLogicResponse(module: "CartModule", model: Owner.CartSummary.empty)
        #expect(String(decoding: response.responseModel, as: UTF8.self) == #"{"currencyCode":"USD","items":[],"total":0}"#)

        let roundTrip = try JSONDecoder().decode(ModuleKitLogicResponse.self, from: JSONEncoder().encode(response))
        #expect(roundTrip == response)
        #expect(try roundTrip.decode(Caller.CartSummary.self) == Caller.CartSummary(items: [], total: 0))
    }

    @Test("Prices keep their exact value through the JSON payload and response")
    func decimalsSurviveJSON() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])
        let price = try #require(Decimal(string: "19.99"))
        let item = Caller.CartItem(id: "p-2", source: Owner.shop, title: "Cable", unitPrice: price, quantity: 3)

        let added = try await registry.rootResolver
            .execute(module: "CartModule", operation: "addToCart", payload: ["item": item])
            .decode(Caller.AddToCartResult.self)

        #expect(added.cart.items.first?.unitPrice == price)
        #expect(added.cart.total == Decimal(string: "59.97"))
    }

    // MARK: Registration rules

    @Test("A module may only draw screens that name it as their owner")
    func ownerMismatchIsRejected() async {
        let registry = ModuleRegistry()
        await #expect(throws: ModuleKitError.contractOwnerMismatch(contract: "ShopScreens", owner: Owner.shop, registeredBy: Owner.cart)) {
            try await registry.registerModule(.testCart, for: [RecordingShopScreens()])
        }
        #expect(registry.rootResolver.registeredModules.isEmpty)
    }

    @Test("Registering a module twice, or two logic contracts for one module, fails")
    func duplicatesAreRejected() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])
        await #expect(throws: ModuleKitError.moduleAlreadyRegistered(Owner.cart)) {
            try await registry.registerModule(.testCart, for: [])
        }
        let other = ModuleRegistry()
        await #expect(throws: ModuleKitError.duplicateProvider("CartModule logic")) {
            try await other.registerModule(.testCart, for: [FakeCartLogic(), FakeCartLogic()])
        }
        #expect(other.rootResolver.registeredModules.isEmpty)
    }

    // MARK: Failures

    @Test("An operation the module does not have fails with its name")
    func unknownOperation() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])
        await #expect(throws: ModuleKitError.unknownOperation(module: "CartModule", operation: "applyCoupon")) {
            _ = try await registry.rootResolver.execute(module: "CartModule", operation: "applyCoupon")
        }
    }

    @Test("Calling a module that is not registered, or has no logic, fails with a clear error")
    func unregisteredModule() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testShop, for: [])
        await #expect(throws: ModuleKitError.moduleNotRegistered("AccountModule")) {
            _ = try await registry.rootResolver.execute(module: "AccountModule", operation: "profile")
        }
        await #expect(throws: ModuleKitError.providerNotRegistered("ECommerceModule logic")) {
            _ = try await registry.rootResolver.execute(module: "ECommerceModule", operation: "featuredProducts")
        }
    }

    @Test("A payload without the fields the owner reads fails with the field's name")
    func incompletePayload() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])
        let resolver = registry.rootResolver

        let missing = try await #require(throws: ModuleKitError.self) {
            _ = try await resolver.execute(module: "CartModule", operation: "addToCart")
        }
        guard case let .incompatibleModel(missingContext, _, actual, _) = missing else {
            Issue.record("Unexpected error \(missing)")
            return
        }
        #expect(missingContext == "CartModule.addToCart")
        #expect(actual == "no JSON")

        let sloppy = try await #require(throws: ModuleKitError.self) {
            _ = try await resolver.execute(module: "CartModule", operation: "addToCart", payload: ["item": Caller.SloppyItem(id: "p-1", title: "Headphones")])
        }
        guard case let .incompatibleModel(context, _, _, reason) = sloppy else {
            Issue.record("Unexpected error \(sloppy)")
            return
        }
        #expect(context == "CartModule.addToCart")
        #expect(reason == "missing \"item.source\"")
    }

    @Test("A caller model that needs a field the owner never sends fails with the field's name")
    func incompatibleResponse() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])

        let response = try await registry.rootResolver.execute(module: "CartModule", operation: "fetchCart")
        let error = try #require(throws: ModuleKitError.self) {
            _ = try response.decode(Caller.StrictSummary.self)
        }
        guard case let .incompatibleModel(context, expected, _, reason) = error else {
            Issue.record("Unexpected error \(error)")
            return
        }
        #expect(context == "CartModule response")
        #expect(expected.hasSuffix("Caller.StrictSummary"))
        #expect(reason == "missing \"loyaltyPoints\"")
    }

    @Test("Module ids encode as bare strings")
    func moduleIdentifierCoding() throws {
        let json = ModuleKitJSON.canonicalString([Owner.cart])
        #expect(json == "[\"CartModule\"]")
    }

    // MARK: Screens

    @MainActor
    @Test("A destination is drawn by its module's provider; a copied screen enum is not")
    func destinations() async throws {
        let registry = ModuleRegistry()
        let screens = RecordingShopScreens()
        try await registry.registerModule(.testShop, for: [screens])
        let resolver = registry.rootResolver

        let destination = ModuleKitDestination(Owner.ShopScreens.productDetail(productID: "p-1"))
        #expect(destination == ModuleKitDestination(Owner.ShopScreens.productDetail(productID: "p-1")))
        #expect(destination != ModuleKitDestination(Owner.ShopScreens.productDetail(productID: "p-2")))

        _ = destination.makeView(resolver: resolver)
        #expect(screens.requested == [.productDetail(productID: "p-1")])

        #expect(throws: ModuleKitError.providerNotRegistered("ECommerceModule screen {\"productDetail\":{\"productID\":\"p-1\"}}")) {
            _ = try resolver.makeView(for: Caller.CopiedShopScreens.productDetail(productID: "p-1"))
        }
        #expect(throws: ModuleKitError.moduleNotRegistered("ECommerceModule")) {
            _ = try ModuleRegistry().rootResolver.makeView(for: Owner.ShopScreens.catalog)
        }
    }

    // MARK: Fan-out providers

    @Test("Logic calls are recorded with caller, target and outcome")
    func logicCallsAreTracked() async throws {
        let registry = ModuleRegistry()
        let analytics = RecordingAnalytics()
        try await registry.registerModule(.host(), for: [analytics])
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])
        let shop = registry.resolver(for: Owner.shop)

        _ = try await shop.execute(module: "CartModule", operation: "itemCount")
        _ = try? await shop.execute(module: "CartModule", operation: "applyCoupon")

        let calls = analytics.events.filter { $0.category == .logic }
        #expect(calls.map(\.name) == ["CartModule.itemCount", "CartModule.applyCoupon"])
        #expect(calls.allSatisfy { $0.module == Owner.shop && $0.parameters["target"] == "CartModule" })
        #expect(calls.map { $0.parameters["operation"] } == ["itemCount", "applyCoupon"])
        #expect(calls.map { $0.parameters["status"] } == ["success", "failure"])
    }

    @Test("Feature flags come from the owners' descriptors and fall back to their default value")
    func featureFlags() async throws {
        let registry = ModuleRegistry()
        #expect(registry.rootResolver.isEnabled(.wishlist) == true)
        #expect(registry.rootResolver.isEnabled(.expressCheckout) == false)

        try await registry.registerModule(.testCart, for: [])
        try await registry.registerModule(.testShop, for: [])
        try await registry.registerModule(.host(), for: [StaticFlags(values: ["cart.expressCheckout": true])])

        #expect(registry.rootResolver.featureFlags.map(\.key) == ["cart.expressCheckout", "shop.wishlist"])
        #expect(registry.rootResolver.isEnabled(.expressCheckout) == true)
        #expect(registry.rootResolver.isEnabled(.wishlist) == true)
    }

    @Test("Search and deep links fan out to every provider")
    func searchAndDeepLinks() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testShop, for: [FakeSearch(titles: ["Headphones", "Hoodie", "Laptop"])])

        let results = await registry.rootResolver.search("ho")
        #expect(results.map(\.title) == ["Headphones", "Hoodie"])

        let destination = registry.rootResolver.destination(for: ModuleKitDeepLink.url("ecommerce", "search"))
        #expect(destination == ModuleKitDestination(Owner.ShopScreens.search))
        #expect(registry.rootResolver.destination(for: ModuleKitDeepLink.url("unknown")) == nil)
    }

    // MARK: Discovery

    @Test("Capabilities describe registered modules")
    func discovery() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])
        try await registry.registerModule(.testShop, for: [RecordingShopScreens(), FakeSearch(titles: [])])

        #expect(registry.rootResolver.capabilities(of: Owner.cart) == ["Logic"])
        #expect(registry.rootResolver.capabilities(of: Owner.shop) == ["Presentation", "Deep links", "Search"])
    }
}
