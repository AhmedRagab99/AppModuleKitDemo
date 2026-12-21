import Foundation
import ModuleKit
import NetworkingModule

/// The demo shop server, running in-process behind `StubTransport`.
enum ECommerceBackend {
    static func install(on server: StubTransport) {
        server.on(.get, "/products") { _ in
            .json(products)
        }
        server.on(.get, "/products/search") { request in
            let query = request.query["q", default: ""]
            let matches = products.filter {
                $0.name.localizedCaseInsensitiveContains(query)
                    || $0.brand.localizedCaseInsensitiveContains(query)
                    || $0.category.localizedCaseInsensitiveContains(query)
            }
            return .json(matches)
        }
        server.on(.get, "/products/:id") { request in
            guard let product = products.first(where: { $0.id == request.parameters["id"] }) else {
                return .error(404, "This product is no longer available.")
            }
            return .json(product)
        }
    }

    static let products: [ECommerceProductModel] = [
        .init(id: "p-101", name: "Studio Headphones", brand: "Sonic", category: "Audio", price: Decimal(string: "199.00")!, rating: 4.8, summary: "Over-ear, active noise cancelling, 40 hours of battery.", systemImage: "headphones", isFeatured: true),
        .init(id: "p-102", name: "Smart Speaker", brand: "Sonic", category: "Audio", price: Decimal(string: "89.00")!, rating: 4.5, summary: "Room-filling sound with a built-in voice assistant.", systemImage: "hifispeaker", isFeatured: false),
        .init(id: "p-201", name: "Fitness Watch", brand: "Pulse", category: "Wearables", price: Decimal(string: "249.00")!, rating: 4.7, summary: "Heart rate, GPS and sleep tracking in a light case.", systemImage: "applewatch", isFeatured: true),
        .init(id: "p-301", name: "Ultrabook 14", brand: "Nimbus", category: "Computers", price: Decimal(string: "1299.00")!, rating: 4.6, summary: "14-inch display, 18 hours of battery, 1 kg.", systemImage: "laptopcomputer", isFeatured: true),
        .init(id: "p-302", name: "Mechanical Keyboard", brand: "Nimbus", category: "Computers", price: Decimal(string: "129.00")!, rating: 4.4, summary: "Hot-swappable switches with per-key lighting.", systemImage: "keyboard", isFeatured: false),
        .init(id: "p-401", name: "Phone Pro", brand: "Orbit", category: "Phones", price: Decimal(string: "999.00")!, rating: 4.9, summary: "Triple camera, all-day battery, satellite messaging.", systemImage: "iphone", isFeatured: false),
        .init(id: "p-501", name: "Mirrorless Camera", brand: "Lumen", category: "Cameras", price: Decimal(string: "849.00")!, rating: 4.7, summary: "24 MP sensor, 4K video and a weather-sealed body.", systemImage: "camera", isFeatured: false),
        .init(id: "p-601", name: "Game Controller", brand: "Arcade", category: "Gaming", price: Decimal(string: "59.00")!, rating: 4.3, summary: "Wireless controller with haptics for phone, tablet and Mac.", systemImage: "gamecontroller", isFeatured: true),
        .init(id: "p-701", name: "Everyday Tee", brand: "Thread", category: "Fashion", price: Decimal(string: "24.00")!, rating: 4.2, summary: "Organic cotton t-shirt in a relaxed fit.", systemImage: "tshirt", isFeatured: false),
        .init(id: "p-702", name: "Commuter Backpack", brand: "Thread", category: "Fashion", price: Decimal(string: "79.00")!, rating: 4.6, summary: "Water-resistant, with a padded 16-inch laptop sleeve.", systemImage: "backpack", isFeatured: false),
        .init(id: "p-703", name: "Reading Glasses", brand: "Thread", category: "Fashion", price: Decimal(string: "39.00")!, rating: 4.1, summary: "Blue-light filtering lenses in a light frame.", systemImage: "eyeglasses", isFeatured: false),
        .init(id: "p-801", name: "Desk Lamp", brand: "Glow", category: "Home", price: Decimal(string: "45.00")!, rating: 4.4, summary: "Dimmable LED lamp with a warm-to-cool range.", systemImage: "lamp.desk", isFeatured: false),
    ]
}
