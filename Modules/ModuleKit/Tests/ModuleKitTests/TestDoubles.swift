import Foundation
import ModuleKit
import SwiftUI

/// Minimal Cart implementation, written against the owner's contract only.
struct FakeCartLogic: ModuleKitLogicProvider {
    var returnsWrongType = false

    func execute(for providers: [Owner.CartLogic], using additionalData: ModuleKitAdditionalData) async throws -> ModuleKitLogicResult<Owner.CartLogic> {
        var result = ModuleKitLogicResult<Owner.CartLogic>()
        for provider in providers {
            switch provider {
            case .addToCart:
                let item = try additionalData.value(for: Owner.CartLogic.DataKeys.item, as: Owner.CartItem.self)
                var cart = Owner.CartSummary.empty
                cart.items = [item]
                cart.total = item.unitPrice * Decimal(item.quantity)
                result[provider] = Owner.AddToCartResult(addedItem: item, cart: cart, message: "Added \(item.title)")
            case .itemCount:
                result[provider] = returnsWrongType ? "one" : 1
            case .removeItems:
                result[provider] = "Removed"
            case .fetchCart:
                result[provider] = Owner.CartSummary.empty
            }
        }
        return result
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

/// Payment's journeys: each one completes at once with a receipt.
struct InstantPaymentJourneys: ModuleKitJourneyProvider {
    func makeJourney(
        _ journey: Owner.PaymentJourneys,
        using additionalData: ModuleKitAdditionalData,
        completion: @escaping @MainActor (ModuleKitJourneyOutcome) -> Void
    ) -> AnyView {
        let amount = additionalData.optionalValue(for: "payment.amount", as: Decimal.self) ?? 0
        completion(.completed(Owner.Receipt(id: "r-1", amount: amount, sources: [Owner.cart], date: Date(timeIntervalSince1970: 0))))
        return AnyView(EmptyView())
    }
}

@MainActor
final class OutcomeBox {
    var outcome: ModuleKitJourneyOutcome?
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

actor EventCollector: ModuleKitLifecycleProvider {
    private(set) var names: [ModuleKitEvent.Name] = []
    func handle(_ event: ModuleKitEvent) async { names.append(event.name) }
}

extension ModuleKitEvent.Name {
    static let cartDidChange: Self = "cart.didChange"
}

extension ModuleKitFeatureFlag {
    static let expressCheckout = ModuleKitFeatureFlag(key: "cart.expressCheckout", title: "Express checkout", summary: "", owner: Owner.cart, defaultValue: false)
    static let applePay = ModuleKitFeatureFlag(key: "payment.applePay", title: "Apple Pay", summary: "", owner: Owner.payment, defaultValue: true)
}

extension ModuleDescriptor {
    static let testCart = ModuleDescriptor(id: Owner.cart, displayName: "Cart", summary: "", systemImage: "cart", featureFlags: [.expressCheckout])
    static let testShop = ModuleDescriptor(id: Owner.shop, displayName: "Shop", summary: "", systemImage: "bag")
    static let testPayment = ModuleDescriptor(id: Owner.payment, displayName: "Payments", summary: "", systemImage: "creditcard", featureFlags: [.applePay])
}
