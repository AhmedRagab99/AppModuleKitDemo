import CachingModule
import Foundation
import ModuleKit
import Testing
@testable import CartModule

/// Stands in for LoginModule: answers Login's operations with Login's JSON shape. Cart reads
/// it with its own, smaller models (`Domain/LoginSession.swift`).
private struct FakeLogin: ModuleKitLogicContract {
    struct User: Encodable {
        let id: String
        let fullName: String
        let email: String
        let phoneNumber: String
        let deliveryAddress: String
    }

    struct Session: Encodable {
        let user: User?
        let accessToken: String?
    }

    let session: Session

    func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse {
        switch operation {
        case "currentSession":
            return try ModuleKitLogicResponse(module: module, model: session)
        case "isAuthenticated":
            return try ModuleKitLogicResponse(module: module, model: session.user != nil)
        case "currentUser":
            guard let user = session.user else { throw ModuleKitError.unauthenticated }
            return try ModuleKitLogicResponse(module: module, model: user)
        default:
            throw ModuleKitError.unknownOperation(module: module, operation: operation)
        }
    }
}

/// Stands in for ECommerceModule: answers `productDetails` with the shop's full product JSON.
private struct FakeShop: ModuleKitLogicContract {
    struct Product: Encodable {
        let id: String
        let name: String
        let brand: String
        let category: String
        let price: Decimal
        let rating: Double
        let summary: String
        let systemImage: String
        let isFeatured: Bool
    }

    private struct ProductDetailsInput: Decodable { let productID: String }

    static let headphones = Product(id: "p-1", name: "Headphones", brand: "Sonic", category: "Audio", price: 10, rating: 4.5, summary: "", systemImage: "headphones", isFeatured: true)

    func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse {
        switch operation {
        case "productDetails":
            let productID = try ModuleKitJSON.decode(ProductDetailsInput.self, from: payload, context: operation).productID
            guard productID == Self.headphones.id else { throw ModuleKitError.failure("No product \(productID).") }
            return try ModuleKitLogicResponse(module: module, model: Self.headphones)
        case "featuredProducts":
            return try ModuleKitLogicResponse(module: module, model: [Self.headphones])
        default:
            throw ModuleKitError.unknownOperation(module: module, operation: operation)
        }
    }
}

/// Stands in for AppModule: answers `appInfo` with the shell's JSON shape.
private struct FakeApp: ModuleKitLogicContract {
    struct Info: Encodable {
        let appName: String
        let version: String
        let build: String
        let registeredModules: [String]
    }

    func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse {
        guard operation == "appInfo" else { throw ModuleKitError.unknownOperation(module: module, operation: operation) }
        return try ModuleKitLogicResponse(module: module, model: Info(appName: "AppModuleKit", version: "1.2", build: "34", registeredModules: ["CartModule"]))
    }
}

private struct UpdateQuantityPayload: Encodable {
    let itemID: String
    let quantity: Int
}

/// How another module calls Cart: by name, decoding the JSON into the model it needs.
extension ModuleKitResolver {
    fileprivate func cart<Model: Decodable>(_ operation: String, as type: Model.Type) async throws -> Model {
        try await execute(module: "CartModule", operation: operation).decode(Model.self)
    }

    fileprivate func cart<Model: Decodable>(_ operation: String, _ payload: some Encodable, as type: Model.Type) async throws -> Model {
        try await execute(module: "CartModule", operation: operation, payload: payload).decode(Model.self)
    }
}

@Suite("CartModule logic")
@MainActor
struct CartModuleTests {
    private let signedIn = FakeLogin.Session(
        user: FakeLogin.User(id: "user-42", fullName: "Test User", email: "", phoneNumber: "", deliveryAddress: ""),
        accessToken: "token-test"
    )

    /// Registers a fake Login and CartModule, and returns a resolver attributed to ECommerce.
    private func makeCaller(session: FakeLogin.Session = .init(user: nil, accessToken: nil)) async throws -> any ModuleKitResolver {
        let registry = ModuleRegistry()
        try await registry.registerModule(
            ModuleDescriptor(id: "LoginModule", displayName: "Login", summary: "", systemImage: "person"),
            for: [FakeLogin(session: session)]
        )
        let providers = CartModule.makeProviders(resolver: registry.resolver(for: .cart), cache: InMemoryCacheStore())
        try await registry.registerModule(CartModule.descriptor, for: providers)
        return registry.resolver(for: .eCommerce)
    }

    private func item(_ id: String, price: Decimal, quantity: Int = 1) -> CartItemModel {
        CartItemModel(id: id, source: .eCommerce, title: id, subtitle: "", unitPrice: price, quantity: quantity, systemImage: "bag")
    }

    @Test("addToCart merges the same item and tags the signed-in owner")
    func addToCartMerges() async throws {
        let caller = try await makeCaller(session: signedIn)
        _ = try await caller.cart("addToCart", ["item": item("p-1", price: 10)], as: AddToCartModuleModel.self)
        let added = try await caller.cart("addToCart", ["item": item("p-1", price: 10, quantity: 2)], as: AddToCartModuleModel.self)

        #expect(added.addedItem.quantity == 3)
        #expect(added.cart.items.count == 1)
        #expect(added.cart.ownerUserID == "user-42")
        #expect(added.message == "Added p-1 to your cart.")
    }

    @Test("Orders ship free from $50; tax is 8%")
    func pricing() async throws {
        let caller = try await makeCaller()
        var summary = try await caller.cart("addToCart", ["item": item("p-1", price: 20)], as: AddToCartModuleModel.self)
        #expect(summary.cart.deliveryFee == Decimal(string: "5.99"))
        #expect(summary.cart.tax == Decimal(string: "1.6"))

        summary = try await caller.cart("addToCart", ["item": item("p-2", price: 40)], as: AddToCartModuleModel.self)
        #expect(summary.cart.deliveryFee == 0)
        #expect(summary.cart.subtotal == 60)
        #expect(summary.cart.total == 60 + Decimal(string: "4.8")!)
        #expect(summary.cart.sources == [.eCommerce])
    }

    @Test("removeItems returns a message")
    func removeItems() async throws {
        let caller = try await makeCaller()
        _ = try await caller.cart("addToCart", ["item": item("p-1", price: 5)], as: AddToCartModuleModel.self)
        let message = try await caller.cart("removeItems", ["itemIDs": ["p-1", "missing"]], as: String.self)
        #expect(message == "Removed 1 item.")
        #expect(try await caller.cart("itemCount", as: Int.self) == 0)
    }

    @Test("Quantity zero removes the item; clearCart empties the cart")
    func quantityAndClear() async throws {
        let caller = try await makeCaller()

        _ = try await caller.cart("addToCart", ["item": item("p-1", price: 5, quantity: 2)], as: AddToCartModuleModel.self)
        #expect(try await caller.cart("itemCount", as: Int.self) == 2)

        let updated = try await caller.cart("updateQuantity", UpdateQuantityPayload(itemID: "p-1", quantity: 0), as: CartSummaryModel.self)
        #expect(updated.isEmpty)

        _ = try await caller.cart("addToCart", ["item": item("p-2", price: 5)], as: AddToCartModuleModel.self)
        let cleared = try await caller.cart("clearCart", as: CartSummaryModel.self)
        #expect(cleared == .empty)
    }

    @Test("A caller reads the response with its own, smaller model")
    func callerModel() async throws {
        struct Added: Decodable { let message: String }
        struct Summary: Decodable { let total: Decimal }

        let caller = try await makeCaller()
        let added = try await caller.cart("addToCart", ["item": item("p-1", price: 50)], as: Added.self)
        #expect(added.message == "Added p-1 to your cart.")
        #expect(try await caller.cart("fetchCart", as: Summary.self).total == 54)
    }

    @Test("An unknown operation or a payload without its fields fails with a clear error")
    func badCalls() async throws {
        let caller = try await makeCaller()
        await #expect(throws: ModuleKitError.unknownOperation(module: "CartModule", operation: "applyCoupon")) {
            _ = try await caller.execute(module: "CartModule", operation: "applyCoupon")
        }
        let error = try await #require(throws: ModuleKitError.self) {
            _ = try await caller.execute(module: "CartModule", operation: "updateQuantity", payload: ["itemID": "p-1"])
        }
        guard case let .incompatibleModel(context, _, _, reason) = error else {
            Issue.record("Unexpected error \(error)")
            return
        }
        #expect(context == "CartModule.updateQuantity")
        #expect(reason == "missing \"quantity\"")
    }

    @Test("An item added while the cart is still loading is kept")
    func addDuringFirstLoad() async throws {
        let registry = ModuleRegistry()
        let cache = SlowFirstReadCache(delaying: "cart", by: .milliseconds(100))
        try await registry.registerModule(CartModule.descriptor, for: CartModule.makeProviders(resolver: registry.resolver(for: .cart), cache: cache))
        let caller = registry.resolver(for: .eCommerce)

        // The Cart tab reads the cart at launch; the read from disk is slow.
        async let firstRead = caller.cart("fetchCart", as: CartSummaryModel.self)
        try await Task.sleep(for: .milliseconds(20))
        // Meanwhile the shop adds an item.
        let item = CartItemModel(id: "p-801", source: .eCommerce, title: "Desk Lamp", subtitle: "Glow", unitPrice: 45, systemImage: "lamp.desk")
        _ = try await caller.cart("addToCart", ["item": item], as: AddToCartModuleModel.self)
        _ = try await firstRead

        #expect(try await caller.cart("itemCount", as: Int.self) == 1)
    }

    @Test("The cart screen reads the shop's data and the app's name and build, tagged with the module that answered")
    func otherModulesData() async throws {
        let registry = ModuleRegistry()
        try await registry.registerModule(ModuleDescriptor(id: "ECommerceModule", displayName: "Shop", summary: "", systemImage: "bag"), for: [FakeShop()])
        try await registry.registerModule(ModuleDescriptor(id: "AppModule", displayName: "App", summary: "", systemImage: "app"), for: [FakeApp()])
        let dependencies = CartDependencies(resolver: registry.resolver(for: .cart), repository: CartRepository(cache: InMemoryCacheStore()))

        let otherModuleItem = CartItemModel(id: "p-1", source: "OtherModule", title: "Same id, other module", subtitle: "", unitPrice: 1, systemImage: "bag")
        let details = try #require(await dependencies.shopDetails.details(for: [item("p-1", price: 10), item("p-unknown", price: 1), otherModuleItem]))
        #expect(details.module == "ECommerceModule")
        #expect(details.model.keys.sorted() == ["p-1"])
        #expect(details.model["p-1"]?.category == "Audio")
        #expect(details.model["p-1"]?.rating == 4.5)

        let picks = try #require(await dependencies.recommendations.recommendations())
        #expect(picks.module == "ECommerceModule")
        #expect(picks.model.map(\.id) == ["p-1"])

        let info = try #require(await dependencies.appInfo.appInfo())
        #expect(info == FromModule(module: "AppModule", model: AppInfoModel(appName: "AppModuleKit", version: "1.2", build: "34")))

        // A host without the shop or AppModule: nothing to show, no error.
        let alone = CartDependencies(resolver: ModuleRegistry().resolver(for: .cart), repository: CartRepository(cache: InMemoryCacheStore()))
        #expect(await alone.shopDetails.details(for: [item("p-1", price: 10)]) == nil)
        #expect(await alone.recommendations.recommendations() == nil)
        #expect(await alone.appInfo.appInfo() == nil)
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
