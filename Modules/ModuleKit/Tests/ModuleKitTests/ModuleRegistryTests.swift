import Foundation
import Testing
@testable import ModuleKit

@Suite("ModuleRegistry")
struct ModuleRegistryTests {
    // MARK: Logic across modules

    @Test("A module calls another module's logic through its own mirror of the contract")
    func crossModuleLogicCall() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])

        // "PaymentModule" knows only Mirror.*: its copy of Cart's contract.
        let payment = registry.resolver(for: Owner.payment)
        let added: Mirror.AddToCartResult = try await payment.logic(Mirror.CartLogic.self).execute(
            .addToCart,
            using: [Mirror.CartLogic.DataKeys.item: Mirror.CartItem.sample]
        )

        #expect(added.message == "Added Headphones")
        #expect(added.cart.items == [.sample])
        #expect(added.cart.total == 99)
    }

    @Test("The owner's own contract works too, without converting anything")
    func ownerContract() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])

        let cart = try await registry.rootResolver.logic(Owner.CartLogic.self).execute(.fetchCart, as: Owner.CartSummary.self)
        #expect(cart == .empty)
    }

    @Test("Several operations run in one call")
    func batchExecution() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])

        let result = try await registry.rootResolver.logic(Mirror.CartLogic.self).execute(for: [.itemCount, .fetchCart])

        #expect(try result.value(for: .itemCount, as: Int.self) == 1)
        #expect(try result.value(for: .fetchCart, as: Mirror.CartSummary.self).items.isEmpty)
    }

    // MARK: Registration rules

    @Test("A module may only implement contracts that name it as their owner")
    func ownerMismatchIsRejected() async {
        let registry = ModuleRegistry()
        await #expect(throws: ModuleKitError.contractOwnerMismatch(contract: "CartLogic", owner: Owner.cart, registeredBy: Owner.shop)) {
            try await registry.registerModule(.testShop, for: [FakeCartLogic()])
        }
        #expect(registry.rootResolver.registeredModules.isEmpty)
    }

    @Test("Registering a module twice, or an API name twice, fails")
    func duplicatesAreRejected() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])
        await #expect(throws: ModuleKitError.moduleAlreadyRegistered(Owner.cart)) {
            try await registry.registerModule(.testCart, for: [])
        }
        let other = ModuleRegistry()
        await #expect(throws: ModuleKitError.duplicateProvider("CartModule.addToCart")) {
            try await other.registerModule(.testCart, for: [FakeCartLogic(), FakeCartLogic()])
        }
        #expect(other.rootResolver.registeredModules.isEmpty)
    }

    // MARK: Contract checks

    @Test("Outputs must match the owner's moduleProvidersApisTypes")
    func contractViolation() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic(returnsWrongType: true)])
        await #expect(throws: ModuleKitError.contractViolation(api: "CartModule.itemCount", expected: "Int", actual: "String")) {
            _ = try await registry.rootResolver.logic(Mirror.CartLogic.self).execute(.itemCount, as: Int.self)
        }
    }

    @Test("Required keys are checked before the call, from both copies of the contract")
    func missingRequiredKey() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])
        let resolver = registry.rootResolver

        await #expect(throws: ModuleKitError.missingAdditionalData(key: "cart.item", expected: "value required by CartModule.addToCart")) {
            _ = try await resolver.logic(Mirror.CartLogic.self).execute(.addToCart, as: Mirror.AddToCartResult.self)
        }
        // This mirror forgot that addToCart needs an item; the owner's list still applies.
        await #expect(throws: ModuleKitError.missingAdditionalData(key: "cart.item", expected: "value required by CartModule.addToCart")) {
            _ = try await resolver.logic(Mirror.LaxCartLogic.self).execute(.addToCart, as: Mirror.AddToCartResult.self)
        }
    }

    @Test("Calling a module that is not registered fails with a clear error")
    func unregisteredModule() async {
        let registry = ModuleRegistry()
        let client = registry.rootResolver.logic(Mirror.TelecomLogic.self)
        #expect(client.isAvailable == false)
        await #expect(throws: ModuleKitError.moduleNotRegistered("TelecomModule")) {
            _ = try await client.execute(.lineBalance, as: Decimal.self)
        }
    }

    @Test("A mirror that names an operation the owner lacks is not available")
    func driftedOperation() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])

        let drifted = registry.rootResolver.logic(Mirror.DriftedCartLogic.self)
        #expect(drifted.isAvailable == false)
        #expect(registry.rootResolver.logic(Mirror.CartLogic.self).isAvailable)
        await #expect(throws: ModuleKitError.providerNotRegistered("CartModule.applyCoupon")) {
            _ = try await drifted.execute(.applyCoupon, as: Mirror.CartSummary.self)
        }
    }

    @Test("A mirror model that needs a field the owner never sends fails with the field's name")
    func incompatibleModel() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])

        let error = try await #require(throws: ModuleKitError.self) {
            _ = try await registry.rootResolver.logic(Mirror.StrictCartLogic.self).execute(.fetchCart, as: Mirror.StrictSummary.self)
        }
        guard case let .incompatibleModel(context, expected, actual, reason) = error else {
            Issue.record("Unexpected error \(error)")
            return
        }
        #expect(context == "CartModule.fetchCart")
        #expect(expected.hasSuffix("Mirror.StrictSummary"))
        #expect(actual.hasSuffix("Owner.CartSummary"))
        #expect(reason == "missing \"loyaltyPoints\"")
    }

    @Test("additionalData values are converted to the reader's type, or rejected")
    func additionalDataConversion() throws {
        let data: ModuleKitAdditionalData = ["item": Mirror.CartItem.sample, "count": 3]

        let item = try data.value(for: "item", as: Owner.CartItem.self)
        #expect(item.title == "Headphones")
        #expect(item.source == Owner.shop)
        #expect(throws: ModuleKitError.invalidAdditionalData(key: "count", expected: "String", actual: "Int")) {
            _ = try data.value(for: "count", as: String.self)
        }
        #expect(data.optionalValue(for: "item", as: Mirror.Receipt.self) == nil)
    }

    @Test("Module ids encode as bare strings")
    func moduleIdentifierCoding() throws {
        let json = ModuleKitJSON.canonicalString([Owner.cart])
        #expect(json == "[\"CartModule\"]")
    }

    // MARK: Screens & journeys across modules

    @MainActor
    @Test("A screen opened with a mirror enum is drawn by the owner's provider")
    func screensAcrossModules() async throws {
        let registry = ModuleRegistry()
        let screens = RecordingShopScreens()
        try await registry.registerModule(.testShop, for: [screens])
        let cart = registry.resolver(for: Owner.cart)

        let destination = ModuleKitDestination(Mirror.ShopScreens.productDetail(productID: "p-1"))
        #expect(destination == ModuleKitDestination(Owner.ShopScreens.productDetail(productID: "p-1")))
        #expect(destination != ModuleKitDestination(Owner.ShopScreens.productDetail(productID: "p-2")))

        _ = destination.makeView(resolver: cart)
        #expect(screens.requested == [.productDetail(productID: "p-1")])

        #expect(cart.canShow(Mirror.ShopScreens.productDetail(productID: "p-9")))
        #expect(cart.canShow(Mirror.ShopScreens.compare) == false)
        #expect(throws: ModuleKitError.providerNotRegistered("ECommerceModule screen {\"compare\":{}}")) {
            _ = try cart.makeView(for: Mirror.ShopScreens.compare)
        }
        #expect(throws: ModuleKitError.moduleNotRegistered("PaymentModule")) {
            _ = try ModuleRegistry().rootResolver.makeJourney(Mirror.PaymentJourneys.checkout) { _ in }
        }
    }

    @MainActor
    @Test("A journey started with a mirror enum completes with a model the caller can read")
    func journeysAcrossModules() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testPayment, for: [InstantPaymentJourneys()])
        let cart = registry.resolver(for: Owner.cart)
        let box = OutcomeBox()

        #expect(cart.canStart(Mirror.PaymentJourneys.checkout))
        #expect(cart.canStart(Mirror.PaymentJourneys.refund) == false)

        let request = ModuleKitJourneyRequest(Mirror.PaymentJourneys.checkout, using: ["payment.amount": Decimal(42)])
        _ = try request.makeView(resolver: cart) { box.outcome = $0 }

        let receipt = try #require(box.outcome?.output(as: Mirror.Receipt.self))
        #expect(receipt == Mirror.Receipt(id: "r-1", amount: 42))
        #expect(box.outcome?.output(as: Owner.Receipt.self)?.sources == [Owner.cart])
    }

    // MARK: Contract checks without calls

    @Test("A mirror that matches its owner passes the contract check")
    func matchingMirror() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])

        let report = ModuleKitContractUsage.logic(Mirror.CartLogic.self).verify(in: registry.rootResolver)
        #expect(report == ModuleKitContractReport())
    }

    @Test("The contract check names each kind of drift")
    func driftIsReported() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])
        let resolver = registry.rootResolver

        #expect(ModuleKitContractUsage.logic(Mirror.DriftedCartLogic.self).verify(in: resolver).problems == [
            "CartModule.applyCoupon is not implemented",
        ])
        #expect(ModuleKitContractUsage.logic(Mirror.LaxCartLogic.self).verify(in: resolver).problems == [
            "CartModule.addToCart requires cart.item, which the mirror does not list",
        ])
        #expect(ModuleKitContractUsage.logic(Mirror.StrictCartLogic.self).verify(in: resolver).problems == [
            "CartModule.fetchCart output: missing \"loyaltyPoints\"",
        ])
        #expect(ModuleKitContractUsage.logic(Mirror.SloppyCartLogic.self).verify(in: resolver).problems == [
            "CartModule.addToCart input \"cart.item\": missing \"source\"",
        ])
        #expect(ModuleKitContractUsage.logic(Mirror.TelecomLogic.self).verify(in: resolver).problems == [
            "TelecomModule is not registered, so TelecomLogic cannot be checked",
        ])
    }

    @Test("A module's declared usages are checked together, screens and journeys included")
    func moduleUsages() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])
        try await registry.registerModule(.testShop, for: [RecordingShopScreens()])
        try await registry.registerModule(.testPayment, for: [InstantPaymentJourneys()])

        let report = registry.rootResolver.verifyContracts(usedBy: ConsumerModule.self)
        #expect(report.problems == [
            "ConsumerModule → CartModule.fetchCart output: missing \"loyaltyPoints\"",
            "ConsumerModule → PaymentModule cannot start \"refund\"",
        ])
    }

    @Test("Placeholders fill every field, optional ones and array elements included")
    func placeholders() throws {
        let summary = try ModuleKitModelSample.make(Owner.CartSummary.self)
        #expect(summary.items.count == 1)
        #expect(summary.ownerUserID == "sample")
        #expect(ModuleKitModelSample.compatibility(from: Owner.CartSummary.self, to: Mirror.CartSummary.self) == .compatible)
        #expect(ModuleKitModelSample.compatibility(from: Mirror.CartSummary.self, to: Owner.CartSummary.self) == .incompatible("missing \"currencyCode\""))
    }

    // MARK: Fan-out providers

    @Test("Logic calls are recorded with caller and target")
    func logicCallsAreTracked() async throws {
        let registry = ModuleRegistry()
        let analytics = RecordingAnalytics()
        try await registry.registerModule(.host(), for: [analytics])
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])

        _ = try await registry.resolver(for: Owner.payment).logic(Mirror.CartLogic.self).execute(.itemCount, as: Int.self)

        let call = try #require(analytics.events.first { $0.category == .logic })
        #expect(call.module == Owner.payment)
        #expect(call.parameters["target"] == "CartModule")
        #expect(call.parameters["apis"] == "itemCount")
        #expect(call.parameters["status"] == "success")
    }

    @Test("Feature flags come from the owners' descriptors and fall back to their default value")
    func featureFlags() async throws {
        let registry = ModuleRegistry()
        #expect(registry.rootResolver.isEnabled(.applePay) == true)
        #expect(registry.rootResolver.isEnabled(.expressCheckout) == false)

        try await registry.registerModule(.testCart, for: [])
        try await registry.registerModule(.testPayment, for: [])
        try await registry.registerModule(.host(), for: [StaticFlags(values: ["cart.expressCheckout": true])])

        #expect(registry.rootResolver.featureFlags.map(\.key) == ["cart.expressCheckout", "payment.applePay"])
        #expect(registry.rootResolver.isEnabled(.expressCheckout) == true)
        #expect(registry.rootResolver.isEnabled(.applePay) == true)
    }

    @Test("Broadcast events reach streams and lifecycle providers")
    func events() async throws {
        let registry = ModuleRegistry()
        let collector = EventCollector()
        try await registry.registerModule(.testCart, for: [collector])

        let stream = registry.rootResolver.events(.cartDidChange)
        registry.resolver(for: Owner.cart).broadcast(.cartDidChange, payload: ["itemCount": "2"])

        var iterator = stream.makeAsyncIterator()
        let event = try #require(await iterator.next())
        #expect(event.source == Owner.cart)
        #expect(event.payload["itemCount"] == "2")

        try await Task.sleep(for: .milliseconds(50))
        #expect(await collector.names.contains(.cartDidChange))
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

    @Test("Logic can be run by module and name, and its output encodes to JSON")
    func playground() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic()])

        let output = try await registry.rootResolver.executeLogic(module: Owner.cart, api: "fetchCart")
        #expect(output is Owner.CartSummary)
        #expect(ModuleKitJSON.prettyString(output).contains("\"currencyCode\" : \"USD\""))
        await #expect(throws: ModuleKitError.providerNotRegistered("CartModule.unknown")) {
            _ = try await registry.rootResolver.executeLogic(module: Owner.cart, api: "unknown")
        }
    }

    @Test("Capabilities and the logic catalog describe registered modules")
    func discovery() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(.testCart, for: [FakeCartLogic(), EventCollector()])

        let resolver = registry.rootResolver
        #expect(resolver.capabilities(of: Owner.cart) == ["Logic", "Lifecycle"])
        let catalog = resolver.logicCatalog(for: Owner.cart)
        #expect(catalog.map(\.name) == Owner.CartLogic.apiNames)
        #expect(catalog.first { $0.name == "addToCart" }?.outputType == "AddToCartResult")
    }
}
