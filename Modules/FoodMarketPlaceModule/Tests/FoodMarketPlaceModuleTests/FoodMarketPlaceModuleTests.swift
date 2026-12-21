import CachingModule
import Foundation
import ModuleKit
import Testing
@testable import FoodMarketPlaceModule

@Suite("FoodMarketPlaceModule")
@MainActor
struct FoodMarketPlaceModuleTests {
    private func makeRegistry() async throws -> ModuleRegistry {
        let registry = ModuleRegistry()
        let providers = FoodMarketPlaceModule.makeProviders(resolver: registry.resolver(for: .foodMarketPlace), cache: InMemoryCacheStore(), networkLatency: .zero)
        try await registry.registerModule(FoodMarketPlaceModule.descriptor, for: providers)
        return registry
    }

    @Test("Restaurants and menus through the contract")
    func restaurantsAndMenus() async throws {
        let food = try await makeRegistry().rootResolver.logic(FoodMarketPlaceModuleLogicProviders.self)
        let result = try await food.execute(
            for: [.nearbyRestaurants, .restaurantMenu],
            using: [FoodMarketPlaceModuleLogicProviders.DataKeys.restaurantID: "r-3"]
        )
        let restaurants = try result.value(for: .nearbyRestaurants, as: [FoodRestaurantModel].self)
        let menu = try result.value(for: .restaurantMenu, as: [FoodMenuItemModel].self)
        #expect(restaurants.count == 5)
        #expect(menu.map(\.name) == ["Salmon Roll", "Tonkotsu Ramen"])
    }

    @Test("A payment that included food creates a trackable order")
    func paymentCreatesOrder() async throws {
        let registry = try await makeRegistry()
        let payment = registry.resolver(for: "PaymentModule")

        // Paid items from the shop only: no order.
        payment.broadcast(.paymentDidComplete, payload: ["receiptID": "PAY-1", "sources": "ECommerceModule"])
        // Paid items including food: an order is placed.
        payment.broadcast(.paymentDidComplete, payload: ["receiptID": "PAY-2", "sources": "ECommerceModule,FoodMarketPlaceModule"])
        try await Task.sleep(for: .milliseconds(100))

        let orders: [FoodOrderModel] = try await registry.rootResolver.logic(FoodMarketPlaceModuleLogicProviders.self).execute(.activeOrders)
        #expect(orders.map(\.paymentReceiptID) == ["PAY-2"])
        #expect(orders.first?.status == .confirmed)
    }

    @Test("Order status follows the demo timeline")
    func statusTimeline() {
        let placed = Date(timeIntervalSince1970: 0)
        #expect(FoodService.status(placedAt: placed, now: placed.addingTimeInterval(5)) == .confirmed)
        #expect(FoodService.status(placedAt: placed, now: placed.addingTimeInterval(30)) == .preparing)
        #expect(FoodService.status(placedAt: placed, now: placed.addingTimeInterval(90)) == .onTheWay)
        #expect(FoodService.status(placedAt: placed, now: placed.addingTimeInterval(130)) == .delivered)
    }

    @Test("Restaurants and dishes appear in the app-wide search")
    func search() async throws {
        let registry = try await makeRegistry()
        let results = await registry.rootResolver.search("sushi")
        #expect(results.map(\.title) == ["Sakura Sushi"])
        let dishes = await registry.rootResolver.search("ramen")
        #expect(dishes.first?.destination == ModuleKitDestination(FoodMarketPlaceModulePresentations.dish(restaurantID: "r-3", itemID: "m-32")))
    }

    @Test("An order placed while the orders are still loading is kept")
    func orderPlacedDuringFirstLoad() async throws {
        let cache = SlowFirstReadCache(delaying: "orders", by: .milliseconds(100))
        let service = FoodDependencies(resolver: ModuleRegistry().resolver(for: .foodMarketPlace), cache: cache, networkLatency: .zero).service

        // The Food tab starts reading the orders; the read from disk is slow.
        async let firstRead = service.activeOrders()
        try await Task.sleep(for: .milliseconds(20))
        // Meanwhile Payment completes and the lifecycle provider places an order.
        let order = await service.placeOrder(paymentReceiptID: "PAY-1", deliveryAddress: "1 Infinite Loop")
        _ = await firstRead

        #expect(await service.activeOrders().map(\.id) == [order.id])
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
