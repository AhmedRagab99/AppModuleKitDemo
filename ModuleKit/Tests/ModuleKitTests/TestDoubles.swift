import Foundation
import ModuleKit
import SwiftUI

/// Minimal Cart logic, written with the owner's models only.
struct FakeCartLogic: ModuleKitLogicContract {
    private struct AddToCartInput: Decodable {
        let item: Owner.CartItem
    }

    func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse {
        switch operation {
        case "addToCart":
            let item = try ModuleKitJSON.decode(AddToCartInput.self, from: payload, context: "\(module).\(operation)").item
            var cart = Owner.CartSummary.empty
            cart.items = [item]
            cart.total = item.unitPrice * Decimal(item.quantity)
            return try ModuleKitLogicResponse(module: module, model: Owner.AddToCartResult(addedItem: item, cart: cart, message: "Added \(item.title)"))
        case "itemCount":
            return try ModuleKitLogicResponse(module: module, model: 1)
        case "removeItems":
            return try ModuleKitLogicResponse(module: module, model: "Removed")
        case "fetchCart":
            return try ModuleKitLogicResponse(module: module, model: Owner.CartSummary.empty)
        default:
            throw ModuleKitError.unknownOperation(module: module, operation: operation)
        }
    }
}

/// Draws ECommerce's screens and remembers which ones it was asked for.
final class RecordingShopScreens: ModuleKitPresentationProvider, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [Owner.ShopScreens] = []

    var requested: [Owner.ShopScreens] {
        lock.lock(); defer { lock.unlock() }
        return storage
    }

    var entryScreen: Owner.ShopScreens { .catalog }

    func makeView(for screen: Owner.ShopScreens) -> AnyView {
        lock.lock(); storage.append(screen); lock.unlock()
        return AnyView(Text(String(describing: screen)))
    }
}

final class RecordingAnalytics: ModuleKitAnalyticsProvider, @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [ModuleKitAnalyticsEvent] = []

    var events: [ModuleKitAnalyticsEvent] {
        lock.lock(); defer { lock.unlock() }
        return storage
    }

    func log(_ event: ModuleKitAnalyticsEvent) {
        lock.lock(); defer { lock.unlock() }
        storage.append(event)
    }
}

struct StaticFlags: ModuleKitFeatureFlagProvider {
    let values: [String: Bool]
    func isEnabled(_ flag: ModuleKitFeatureFlag) -> Bool? { values[flag.key] }
}

struct FakeSearch: ModuleKitSearchProvider, ModuleKitDeepLinkProvider {
    let titles: [String]

    func search(_ query: String) async throws -> [ModuleKitSearchResult] {
        titles.filter { $0.localizedCaseInsensitiveContains(query) }.map {
            ModuleKitSearchResult(id: $0, module: Owner.shop, title: $0, subtitle: "", systemImage: "bag", destination: ModuleKitDestination(Owner.ShopScreens.search))
        }
    }

    var supportedDeepLinks: [URL] { [ModuleKitDeepLink.url("ecommerce", "search")] }

    func destination(for url: URL) -> ModuleKitDestination? {
        url.host == "ecommerce" ? ModuleKitDestination(Owner.ShopScreens.search) : nil
    }
}

extension ModuleKitFeatureFlag {
    static let expressCheckout = ModuleKitFeatureFlag(key: "cart.expressCheckout", title: "Express checkout", summary: "", owner: Owner.cart, defaultValue: false)
    static let wishlist = ModuleKitFeatureFlag(key: "shop.wishlist", title: "Wishlist", summary: "", owner: Owner.shop, defaultValue: true)
}

extension ModuleDescriptor {
    static let testCart = ModuleDescriptor(id: Owner.cart, displayName: "Cart", summary: "", systemImage: "cart", featureFlags: [.expressCheckout])
    static let testShop = ModuleDescriptor(id: Owner.shop, displayName: "Shop", summary: "", systemImage: "bag", featureFlags: [.wishlist])
}
