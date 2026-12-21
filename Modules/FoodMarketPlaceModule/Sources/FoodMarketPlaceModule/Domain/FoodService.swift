import CachingModule
import Foundation
import ModuleKit
import NetworkingModule

/// Restaurants and menus (cached) plus the orders created after payment.
actor FoodService {
    private let client: APIClient
    private let cache: any CacheStore
    private var orders: [FoodOrderModel]?
    /// Dishes added to the cart from this module, used to describe the order after payment.
    private var pendingDishes: [String] = []

    /// Demo timeline: confirmed → preparing → on the way → delivered within two minutes.
    static let statusTimeline: [(FoodOrderModel.Status, TimeInterval)] = [
        (.confirmed, 0), (.preparing, 20), (.onTheWay, 60), (.delivered, 120),
    ]

    init(client: APIClient, cache: any CacheStore) {
        self.client = client
        self.cache = cache
    }

    func restaurants() async throws -> [FoodRestaurantModel] {
        let client = client
        return try await cache.value(forKey: "restaurants", expiresIn: 1_800) {
            try await client.send(Endpoint<[FoodRestaurantModel]>(path: "/restaurants"))
        }
    }

    func restaurant(id: String) async throws -> FoodRestaurantModel {
        guard let restaurant = try await restaurants().first(where: { $0.id == id }) else {
            throw ModuleKitError.failure("This restaurant is closed right now.")
        }
        return restaurant
    }

    func menu(restaurantID: String) async throws -> [FoodMenuItemModel] {
        let client = client
        return try await cache.value(forKey: "menu-\(restaurantID)", expiresIn: 1_800) {
            try await client.send(Endpoint<[FoodMenuItemModel]>(path: "/restaurants/\(restaurantID)/menu"))
        }
    }

    func search(_ query: String) async throws -> FoodAPI.SearchResponse {
        try await client.send(Endpoint<FoodAPI.SearchResponse>(path: "/search", query: ["q": query]))
    }

    // MARK: Orders

    func notePendingDish(_ description: String) {
        pendingDishes.append(description)
    }

    /// Creates an order for a payment that included food.
    func placeOrder(paymentReceiptID: String, deliveryAddress: String, now: Date = Date()) async -> FoodOrderModel {
        let order = FoodOrderModel(
            id: "ORD-" + UUID().uuidString.prefix(6).uppercased(),
            paymentReceiptID: paymentReceiptID,
            itemsDescription: pendingDishes.isEmpty ? "Food order" : pendingDishes.joined(separator: ", "),
            deliveryAddress: deliveryAddress,
            placedAt: now,
            estimatedDelivery: now.addingTimeInterval(120),
            status: .confirmed
        )
        pendingDishes.removeAll()
        var all = await loadOrders()
        all.insert(order, at: 0)
        await save(all)
        return order
    }

    /// Orders not delivered yet, with their status moved along the demo timeline.
    func activeOrders(now: Date = Date()) async -> [FoodOrderModel] {
        await loadOrders()
            .map { order in
                var order = order
                order.status = Self.status(placedAt: order.placedAt, now: now)
                return order
            }
            .filter { $0.status != .delivered || now.timeIntervalSince($0.estimatedDelivery) < 30 }
    }

    static func status(placedAt: Date, now: Date) -> FoodOrderModel.Status {
        let elapsed = now.timeIntervalSince(placedAt)
        return statusTimeline.last { elapsed >= $0.1 }?.0 ?? .confirmed
    }

    func reset() async {
        orders = nil
        pendingDishes.removeAll()
    }

    private func loadOrders() async -> [FoodOrderModel] {
        if let orders { return orders }
        let stored = await cache.value(forKey: "orders", as: [FoodOrderModel].self) ?? []
        // The actor ran other calls while this one waited for the cache. If one of them
        // already loaded (and maybe changed) the orders, keep that newer state.
        if let orders { return orders }
        orders = stored
        return stored
    }

    private func save(_ value: [FoodOrderModel]) async {
        orders = value
        await cache.setValue(value, forKey: "orders")
    }
}
