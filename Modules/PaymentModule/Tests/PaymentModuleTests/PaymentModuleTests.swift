import CachingModule
import Foundation
import ModuleKit
import Testing
@testable import PaymentModule

// PaymentModule is tested against fakes written with its own mirrors of the Login and
// Cart contracts, registered under the owners' module ids.

private extension ModuleIdentifier {
    /// Only the id: the tests put a shop item in the cart, Payment never calls the shop.
    static let eCommerce: ModuleIdentifier = "ECommerceModule"
}

private struct FakeLogin: ModuleKitLogicProvider {
    let signedIn: Bool

    func execute(for providers: [LoginModuleLogicProviders], using additionalData: ModuleKitAdditionalData) async throws -> ModuleKitLogicResult<LoginModuleLogicProviders> {
        var result = ModuleKitLogicResult<LoginModuleLogicProviders>()
        let user = LoginUserModel(id: "user-1", fullName: "Pat Payer", email: "pat@example.com")
        for provider in providers {
            switch provider {
            case .isAuthenticated: result[provider] = signedIn
            case .currentUser:
                guard signedIn else { throw ModuleKitError.unauthenticated }
                result[provider] = user
            case .accessToken:
                guard signedIn else { throw ModuleKitError.unauthenticated }
                result[provider] = "token-test"
            }
        }
        return result
    }
}

private actor FakeCartStore {
    var items: [CartItemModel] = [
        CartItemModel(id: "p-1", source: .eCommerce, title: "Speaker", subtitle: "", unitPrice: 50, systemImage: "hifispeaker"),
    ]

    func add(_ item: CartItemModel) { items.append(item) }
    func remove(_ ids: [String]) { items.removeAll { ids.contains($0.id) } }
    func clear() { items = [] }

    func summary() -> CartSummaryModel {
        let total = items.reduce(Decimal(0)) { $0 + $1.lineTotal }
        return CartSummaryModel(items: items, total: total)
    }
}

private struct FakeCart: ModuleKitLogicProvider {
    let store: FakeCartStore

    func execute(for providers: [CartModuleLogicProviders], using additionalData: ModuleKitAdditionalData) async throws -> ModuleKitLogicResult<CartModuleLogicProviders> {
        var result = ModuleKitLogicResult<CartModuleLogicProviders>()
        for provider in providers {
            switch provider {
            case .addToCart:
                let item = try additionalData.value(for: CartModuleLogicProviders.DataKeys.item, as: CartItemModel.self)
                await store.add(item)
                result[provider] = AddToCartModuleModel(cart: await store.summary())
            case .removeItems:
                await store.remove(try additionalData.value(for: CartModuleLogicProviders.DataKeys.itemIDs))
                result[provider] = "removed"
            case .fetchCart:
                result[provider] = await store.summary()
            case .clearCart:
                await store.clear()
                result[provider] = await store.summary()
            }
        }
        return result
    }
}

private struct Flags: ModuleKitFeatureFlagProvider {
    let applePay: Bool
    func isEnabled(_ flag: ModuleKitFeatureFlag) -> Bool? { flag == .paymentApplePay ? applePay : nil }
}

@Suite("PaymentModule")
@MainActor
struct PaymentModuleTests {
    private struct Harness {
        let registry: ModuleRegistry
        let dependencies: PaymentDependencies
        let cart: FakeCartStore
    }

    private func makeHarness(signedIn: Bool = true, applePay: Bool = true) async throws -> Harness {
        let registry = ModuleRegistry()
        let cart = FakeCartStore()
        try await registry.registerModule(ModuleDescriptor(id: .login, displayName: "Login", summary: "", systemImage: "person"), for: [FakeLogin(signedIn: signedIn)])
        try await registry.registerModule(ModuleDescriptor(id: .cart, displayName: "Cart", summary: "", systemImage: "cart"), for: [FakeCart(store: cart)])
        try await registry.registerModule(.host(), for: [Flags(applePay: applePay)])

        let resolver = registry.resolver(for: .payment)
        let dependencies = PaymentDependencies(resolver: resolver, cache: InMemoryCacheStore(), networkLatency: .zero)
        try await registry.registerModule(PaymentModule.descriptor, for: [PaymentModuleKitLogicProviderImpl(dependencies: dependencies)])
        return Harness(registry: registry, dependencies: dependencies, cart: cart)
    }

    @Test("The payment page adds an add-on through CartModuleLogicProviders.addToCart")
    func paymentPageAddsToCart() async throws {
        let harness = try await makeHarness()
        let page = PaymentPageViewModel(dependencies: harness.dependencies, mode: .cart)
        await page.load()
        #expect(page.amount == 50)

        let giftWrap = try #require(PaymentAddOn.all.first)
        await page.add(giftWrap)

        let items = await harness.cart.items
        #expect(items.contains { $0.id == giftWrap.id && $0.source == .payment })
        #expect(page.amount == 50 + giftWrap.price)
        #expect(page.addedAddOnIDs == [giftWrap.id])
    }

    @Test("Paying the cart charges, records the receipt and clears the cart")
    func payCart() async throws {
        let harness = try await makeHarness()
        let events = harness.registry.rootResolver.events(.paymentDidComplete)
        var iterator = events.makeAsyncIterator()

        let page = PaymentPageViewModel(dependencies: harness.dependencies, mode: .cart)
        await page.load()
        let receipt = try #require(await page.pay())

        #expect(receipt.amount == 50)
        #expect(receipt.payerName == "Pat Payer")
        #expect(receipt.sources == [.eCommerce])
        #expect(await harness.cart.items.isEmpty)
        #expect(await iterator.next()?.payload["sources"] == "ECommerceModule")

        let history: [PaymentReceiptModel] = try await harness.registry.rootResolver.logic(PaymentModuleLogicProviders.self).execute(.transactionHistory)
        #expect(history.map(\.id) == [receipt.id])
    }

    @Test("makePayment through the contract requires a signed-in user")
    func requiresLogin() async throws {
        let harness = try await makeHarness(signedIn: false)
        await #expect(throws: ModuleKitError.unauthenticated) {
            _ = try await harness.registry.rootResolver.logic(PaymentModuleLogicProviders.self).execute(
                .makePayment,
                using: [PaymentKeys.amount: Decimal(10), PaymentKeys.reference: "telecom.topUp"],
                as: PaymentReceiptModel.self
            )
        }
    }

    @Test("Large amounts are declined by the payments API")
    func declined() async throws {
        let harness = try await makeHarness()
        await #expect(throws: (any Error).self) {
            _ = try await harness.registry.rootResolver.logic(PaymentModuleLogicProviders.self).execute(
                .makePayment,
                using: [PaymentKeys.amount: Decimal(9_999), PaymentKeys.reference: "big"],
                as: PaymentReceiptModel.self
            )
        }
    }

    @Test("Apple Pay follows the payment.applePay feature flag")
    func applePayFlag() async throws {
        let on = try await makeHarness(applePay: true)
        let off = try await makeHarness(applePay: false)
        let withApplePay: [PaymentMethodModel] = try await on.registry.rootResolver.logic(PaymentModuleLogicProviders.self).execute(.availablePaymentMethods)
        let withoutApplePay: [PaymentMethodModel] = try await off.registry.rootResolver.logic(PaymentModuleLogicProviders.self).execute(.availablePaymentMethods)
        #expect(withApplePay.contains { $0.kind == .applePay })
        #expect(!withoutApplePay.contains { $0.kind == .applePay })
    }
}
