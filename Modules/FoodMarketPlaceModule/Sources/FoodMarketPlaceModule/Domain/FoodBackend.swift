import Foundation
import ModuleKit
import NetworkingModule

enum FoodAPI {
    struct SearchResponse: Codable, Sendable {
        let restaurants: [FoodRestaurantModel]
        let dishes: [FoodMenuItemModel]
    }
}

/// The demo food server, running in-process behind `StubTransport`.
enum FoodBackend {
    static func install(on server: StubTransport) {
        server.on(.get, "/restaurants") { _ in .json(restaurants) }
        server.on(.get, "/restaurants/:id/menu") { request in
            let id = request.parameters["id", default: ""]
            guard restaurants.contains(where: { $0.id == id }) else { return .error(404, "Unknown restaurant.") }
            return .json(menu.filter { $0.restaurantID == id })
        }
        server.on(.get, "/search") { request in
            let query = request.query["q", default: ""]
            return .json(FoodAPI.SearchResponse(
                restaurants: restaurants.filter { $0.name.localizedCaseInsensitiveContains(query) || $0.cuisine.localizedCaseInsensitiveContains(query) },
                dishes: menu.filter { $0.name.localizedCaseInsensitiveContains(query) }
            ))
        }
    }

    static let restaurants: [FoodRestaurantModel] = [
        .init(id: "r-1", name: "Napoli Express", cuisine: "Italian", tagline: "Wood-fired pizza in 20 minutes", rating: 4.7, deliveryTimeMinutes: 25, deliveryFee: Decimal(string: "2.99")!, systemImage: "flame"),
        .init(id: "r-2", name: "Green Bowl", cuisine: "Healthy", tagline: "Salads and grain bowls", rating: 4.6, deliveryTimeMinutes: 20, deliveryFee: Decimal(string: "1.99")!, systemImage: "leaf"),
        .init(id: "r-3", name: "Sakura Sushi", cuisine: "Japanese", tagline: "Fresh rolls and ramen", rating: 4.8, deliveryTimeMinutes: 35, deliveryFee: Decimal(string: "3.49")!, systemImage: "fish"),
        .init(id: "r-4", name: "Morning Brew", cuisine: "Café", tagline: "Coffee, pastries and brunch", rating: 4.5, deliveryTimeMinutes: 15, deliveryFee: Decimal(string: "0.99")!, systemImage: "cup.and.saucer"),
        .init(id: "r-5", name: "Sweet Spot", cuisine: "Desserts", tagline: "Cakes and ice cream", rating: 4.9, deliveryTimeMinutes: 30, deliveryFee: Decimal(string: "2.49")!, systemImage: "birthday.cake"),
    ]

    static let menu: [FoodMenuItemModel] = [
        .init(id: "m-11", restaurantID: "r-1", name: "Margherita", summary: "San Marzano tomato, mozzarella, basil.", price: 12, systemImage: "flame", isPopular: true),
        .init(id: "m-12", restaurantID: "r-1", name: "Diavola", summary: "Spicy salami, chilli oil, mozzarella.", price: 14, systemImage: "flame.fill", isPopular: false),
        .init(id: "m-13", restaurantID: "r-1", name: "Tiramisu", summary: "Mascarpone, espresso, cocoa.", price: 6, systemImage: "birthday.cake", isPopular: false),
        .init(id: "m-21", restaurantID: "r-2", name: "Harvest Bowl", summary: "Quinoa, roasted squash, kale, tahini.", price: 11, systemImage: "leaf", isPopular: true),
        .init(id: "m-22", restaurantID: "r-2", name: "Carrot Ginger Soup", summary: "Slow-cooked, with toasted seeds.", price: 7, systemImage: "carrot", isPopular: false),
        .init(id: "m-31", restaurantID: "r-3", name: "Salmon Roll", summary: "Eight pieces with avocado.", price: 13, systemImage: "fish", isPopular: true),
        .init(id: "m-32", restaurantID: "r-3", name: "Tonkotsu Ramen", summary: "Pork broth, chashu, soft egg.", price: 15, systemImage: "takeoutbag.and.cup.and.straw", isPopular: false),
        .init(id: "m-41", restaurantID: "r-4", name: "Flat White", summary: "Double shot with silky milk.", price: Decimal(string: "4.5")!, systemImage: "cup.and.saucer", isPopular: true),
        .init(id: "m-42", restaurantID: "r-4", name: "Avocado Toast", summary: "Sourdough, chilli flakes, lime.", price: 9, systemImage: "leaf.fill", isPopular: false),
        .init(id: "m-51", restaurantID: "r-5", name: "Chocolate Cake", summary: "Three layers of dark chocolate.", price: 7, systemImage: "birthday.cake", isPopular: true),
        .init(id: "m-52", restaurantID: "r-5", name: "Gelato Trio", summary: "Pistachio, vanilla, raspberry.", price: 8, systemImage: "snowflake", isPopular: false),
    ]
}
