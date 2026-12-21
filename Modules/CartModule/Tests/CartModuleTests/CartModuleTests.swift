import CachingModule
import Foundation
import ModuleKit
import Testing
@testable import CartModule

/// Stands in for LoginModule, written against CartModule's mirror of the Login contract.
private struct FakeLogin: ModuleKitLogicProvider {
    let session: LoginSessionModel

    func execute(for providers: [LoginModuleLogicProviders], using additionalData: ModuleKitAdditionalData) async throws -> ModuleKitLogicResult<LoginModuleLogicProviders> {
        var result = ModuleKitLogicResult<LoginModuleLogicProviders>()
        for provider in providers {
            switch provider {
            case .currentSession: result[provider] = session
            case .isAuthenticated: result[provider] = session.user != nil
            default: throw ModuleKitError.unauthenticated
            }
        }
        return result
    }
}

@Suite("CartModule logic")
@MainActor
struct CartModuleTests {
    private let signedIn = LoginSessionModel(
        user: LoginUserModel(id: "user-42", fullName: "Test User", phoneNumber: "", deliveryAddress: "")
    )

    private func makeCart(session: LoginSessionModel = .signedOut) async throws -> ModuleKitLogicClient<CartModuleLogicProviders> {
        let registry = ModuleRegistry()
        try await registry.registerModule(
            ModuleDescriptor(id: .login, displayName: "Login", summary: "", systemImage: "person"),
            for: [FakeLogin(session: session)]
        )
        let providers = CartModule.makeProviders(resolver: registry.resolver(for: .cart), cache: InMemoryCacheStore())
        try await registry.registerModule(CartModule.descriptor, for: providers)
        // Called the way PaymentModule calls it.
        return registry.resolver(for: .payment).logic(CartModuleLogicProviders.self)
    }

    private func item(_ id: String, source: ModuleIdentifier = .eCommerce, price: Decimal, quantity: Int = 1) -> CartItemModel {
        CartItemModel(id: id, source: source, title: id, subtitle: "", unitPrice: price, quantity: quantity, systemImage: "bag")
    }

    @Test("addToCart merges the same item and tags the signed-in owner")
    func addToCartMerges() async throws {
        let cart = try await makeCart(session: signedIn)
        _ = try await cart.execute(.addToCart, using: [CartKeys.item: item("p-1", price: 10)], as: AddToCartModuleModel.self)
        let added: AddToCartModuleModel = try await cart.execute(.addToCart, using: [CartKeys.item: item("p-1", price: 10, quantity: 2)])

        #expect(added.addedItem.quantity == 3)
        #expect(added.cart.items.count == 1)
        #expect(added.cart.ownerUserID == "user-42")
        #expect(added.message == "Added p-1 to your cart.")
    }

    @Test("Shop orders ship free from $50; food orders pay a delivery fee; tax is 8%")
    func pricing() async throws {
        let cart = try await makeCart()
        var summary: AddToCartModuleModel = try await cart.execute(.addToCart, using: [CartKeys.item: item("p-1", price: 20)])
        #expect(summary.cart.deliveryFee == Decimal(string: "5.99"))
        #expect(summary.cart.tax == Decimal(string: "1.6"))

        summary = try await cart.execute(.addToCart, using: [CartKeys.item: item("p-2", price: 40)])
        #expect(summary.cart.deliveryFee == 0)

        summary = try await cart.execute(.addToCart, using: [CartKeys.item: item("f-1", source: .foodMarketPlace, price: 12)])
        #expect(summary.cart.deliveryFee == Decimal(string: "4.99"))
        #expect(summary.cart.subtotal == 72)
        #expect(summary.cart.total == 72 + Decimal(string: "4.99")! + Decimal(string: "5.76")!)
        #expect(summary.cart.sources == [.eCommerce, .foodMarketPlace])
    }

    @Test("removeItems returns a message (String output, as in the spec)")
    func removeItems() async throws {
        let cart = try await makeCart()
        _ = try await cart.execute(for: [.addToCart], using: [CartKeys.item: item("p-1", price: 5)])
        let message: String = try await cart.execute(.removeItems, using: [CartKeys.itemIDs: ["p-1", "missing"]])
        #expect(message == "Removed 1 item.")
        #expect(try await cart.execute(.itemCount, as: Int.self) == 0)
    }

    @Test("Quantity zero removes the item; clearCart empties and broadcasts")
    func quantityAndClear() async throws {
        let cart = try await makeCart()
        let events = cart.resolver.events(.cartDidChange)
        var iterator = events.makeAsyncIterator()

        _ = try await cart.execute(for: [.addToCart], using: [CartKeys.item: item("p-1", price: 5, quantity: 2)])
        #expect(await iterator.next()?.payload["itemCount"] == "2")

        let updated: CartSummaryModel = try await cart.execute(.updateQuantity, using: [CartKeys.itemID: "p-1", CartKeys.quantity: 0])
        #expect(updated.isEmpty)
        #expect(await iterator.next()?.payload["itemCount"] == "0")

        _ = try await cart.execute(for: [.addToCart], using: [CartKeys.item: item("p-2", price: 5)])
        _ = await iterator.next()
        let cleared: CartSummaryModel = try await cart.execute(.clearCart)
        #expect(cleared == .empty)
    }

    @Test("An item added while the cart is still loading is kept")
    func addDuringFirstLoad() async throws {
        let registry = ModuleRegistry()
        let cache = SlowFirstReadCache(delaying: "cart", by: .milliseconds(100))
        try await registry.registerModule(CartModule.descriptor, for: CartModule.makeProviders(resolver: registry.resolver(for: .cart), cache: cache))
        let cart = registry.resolver(for: .eCommerce).logic(CartModuleLogicProviders.self)

        // The Cart tab reads the cart at launch; the read from disk is slow.
        async let firstRead = cart.execute(.fetchCart, as: CartSummaryModel.self)
        try await Task.sleep(for: .milliseconds(20))
        // Meanwhile the shop adds an item.
        let item = CartItemModel(id: "p-801", source: .eCommerce, title: "Desk Lamp", subtitle: "Glow", unitPrice: 45, systemImage: "lamp.desk")
        _ = try await cart.execute(.addToCart, using: [CartModuleLogicProviders.DataKeys.item: item], as: AddToCartModuleModel.self)
        _ = try await firstRead

        #expect(try await cart.execute(.itemCount, as: Int.self) == 1)
    }
}

/// A cache whose first read of one key returns a snapshot late, like a slow disk read
/// that started before a write and finished after it.
private actor SlowFirstReadCache: CacheStore {
    private let base = InMemoryCacheStore()
    private var delayedKey: String?
    private let delay: Duration

    init(delaying key: String, by delay: Duration) {
        self.delayedKey = key
        self.delay = delay
    }

    func value<Value: Codable & Sendable>(forKey key: String, as type: Value.Type) async -> Value? {
        let snapshot = await base.value(forKey: key, as: type)
        if key == delayedKey {
            delayedKey = nil
            try? await Task.sleep(for: delay)
        }
        return snapshot
    }

    func setValue<Value: Codable & Sendable>(_ value: Value, forKey key: String, expiresIn lifetime: TimeInterval?) async {
        await base.setValue(value, forKey: key, expiresIn: lifetime)
    }

    func removeValue(forKey key: String) async {
        await base.removeValue(forKey: key)
    }

    func removeAll() async {
        await base.removeAll()
    }
}
