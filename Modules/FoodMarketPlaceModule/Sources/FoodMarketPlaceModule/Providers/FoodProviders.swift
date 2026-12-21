import Foundation
import ModuleKit
import SwiftUI

/// FoodMarketPlaceModule's implementation of `FoodMarketPlaceModuleLogicProviders`.
struct FoodMarketPlaceModuleKitLogicProviderImpl: ModuleKitLogicProvider {
    let dependencies: FoodDependencies

    func execute(
        for providers: [FoodMarketPlaceModuleLogicProviders],
        using additionalData: ModuleKitAdditionalData
    ) async throws -> ModuleKitLogicResult<FoodMarketPlaceModuleLogicProviders> {
        var result = ModuleKitLogicResult<FoodMarketPlaceModuleLogicProviders>()
        for provider in providers {
            switch provider {
            case .nearbyRestaurants:
                result[provider] = try await dependencies.service.restaurants()
            case .restaurantMenu:
                let id = try additionalData.value(for: FoodMarketPlaceModuleLogicProviders.DataKeys.restaurantID, as: String.self)
                result[provider] = try await dependencies.service.menu(restaurantID: id)
            case .activeOrders:
                result[provider] = await dependencies.service.activeOrders()
            }
        }
        return result
    }
}

/// Turns a paid cart that contained food into an order. PaymentModule never calls
/// FoodMarketPlaceModule: it broadcasts `paymentDidComplete` and this provider reacts.
struct FoodMarketPlaceModuleLifecycleProvider: ModuleKitLifecycleProvider {
    let dependencies: FoodDependencies

    func handle(_ event: ModuleKitEvent) async {
        switch event.name {
        case .paymentDidComplete:
            let sources = event.payload["sources", default: ""].split(separator: ",").map(String.init)
            guard sources.contains(ModuleIdentifier.foodMarketPlace.rawValue), let receiptID = event.payload["receiptID"] else { return }
            // Login logic: deliver to the signed-in user's address.
            let address = (try? await dependencies.resolver.login.currentUser().deliveryAddress) ?? "Address on file"
            let order = await dependencies.service.placeOrder(paymentReceiptID: receiptID, deliveryAddress: address)
            dependencies.resolver.track("food.orderPlaced", parameters: ["orderID": order.id, "receiptID": receiptID])
        case .cachesDidClear:
            await dependencies.service.reset()
        default:
            break
        }
    }
}

/// Screens and deep links of FoodMarketPlaceModule.
struct FoodMarketPlaceModulePresentationProvider: ModuleKitPresentationProvider, ModuleKitDeepLinkProvider {
    let dependencies: FoodDependencies

    var entryScreen: FoodMarketPlaceModulePresentations { .restaurants }

    @MainActor
    func makeView(for screen: FoodMarketPlaceModulePresentations) -> AnyView {
        switch screen {
        case .restaurants: AnyView(RestaurantListView(dependencies: dependencies))
        case .menu(let restaurantID): AnyView(RestaurantMenuView(dependencies: dependencies, restaurantID: restaurantID))
        case let .dish(restaurantID, itemID): AnyView(DishDetailView(dependencies: dependencies, restaurantID: restaurantID, itemID: itemID))
        case .orderTracking: AnyView(OrderTrackingView(dependencies: dependencies))
        }
    }

    var supportedDeepLinks: [URL] {
        [ModuleKitDeepLink.url("food"), ModuleKitDeepLink.url("food", "restaurant", "r-1"), ModuleKitDeepLink.url("food", "orders")]
    }

    func destination(for url: URL) -> ModuleKitDestination? {
        guard url.scheme == ModuleKitDeepLink.scheme, url.host == "food" else { return nil }
        let segments = ModuleKitDeepLink.pathSegments(of: url)
        switch segments.first {
        case "restaurant" where segments.count > 1:
            return ModuleKitDestination(FoodMarketPlaceModulePresentations.menu(restaurantID: segments[1]))
        case "orders":
            return ModuleKitDestination(FoodMarketPlaceModulePresentations.orderTracking)
        default:
            return ModuleKitDestination(FoodMarketPlaceModulePresentations.restaurants)
        }
    }
}

struct FoodMarketPlaceModuleWidgetProvider: ModuleKitWidgetProvider {
    let dependencies: FoodDependencies

    var widgetOrder: Int { 30 }

    @MainActor
    func makeWidget() -> AnyView {
        AnyView(FoodWidgetView(dependencies: dependencies))
    }
}

/// Restaurants and dishes in the app-wide search.
struct FoodMarketPlaceModuleSearchProvider: ModuleKitSearchProvider {
    let dependencies: FoodDependencies

    func search(_ query: String) async throws -> [ModuleKitSearchResult] {
        let response = try await dependencies.service.search(query)
        let restaurants = response.restaurants.map { restaurant in
            ModuleKitSearchResult(
                id: "food-\(restaurant.id)",
                module: .foodMarketPlace,
                title: restaurant.name,
                subtitle: "\(restaurant.cuisine) · \(restaurant.deliveryTimeMinutes) min",
                systemImage: restaurant.systemImage,
                destination: ModuleKitDestination(FoodMarketPlaceModulePresentations.menu(restaurantID: restaurant.id))
            )
        }
        let dishes = response.dishes.map { dish in
            ModuleKitSearchResult(
                id: "food-\(dish.id)",
                module: .foodMarketPlace,
                title: dish.name,
                subtitle: dish.price.money(),
                systemImage: dish.systemImage,
                destination: ModuleKitDestination(FoodMarketPlaceModulePresentations.dish(restaurantID: dish.restaurantID, itemID: dish.id))
            )
        }
        return restaurants + dishes
    }
}
