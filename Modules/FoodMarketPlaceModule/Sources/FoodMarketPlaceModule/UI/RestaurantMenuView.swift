import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 2: a restaurant's menu.
struct RestaurantMenuView: View {
    @EnvironmentObject private var router: Router
    @State private var restaurant: FoodRestaurantModel?
    @State private var menu: [FoodMenuItemModel] = []
    @State private var errorMessage: String?

    let dependencies: FoodDependencies
    let restaurantID: String

    var body: some View {
        List {
            if let restaurant {
                Section {
                    HStack(spacing: 14) {
                        FoodIcon(systemImage: restaurant.systemImage, size: 64)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(restaurant.cuisine).font(.caption.bold()).foregroundStyle(.red)
                            Text(restaurant.tagline).foregroundStyle(.secondary)
                            Text("\(restaurant.deliveryTimeMinutes) min · delivery \(restaurant.deliveryFee.money())")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
            }
            Section("Menu") {
                ForEach(menu) { item in
                    Button {
                        router.push(FoodRoute.dish(restaurantID: restaurantID, itemID: item.id))
                    } label: {
                        HStack(spacing: 12) {
                            FoodIcon(systemImage: item.systemImage, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(item.name)
                                    if item.isPopular {
                                        Text("Popular").font(.caption2.bold()).foregroundStyle(.red)
                                    }
                                }
                                Text(item.summary).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }
                            Spacer()
                            Text(item.price.money()).monospacedDigit()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .moduleInlineNavigationTitle(restaurant?.name ?? "Menu")
        .toolbar {
            ToolbarItem(placement: .primaryAction) { FoodCartButton(dependencies: dependencies) }
        }
        .navigationDestination(for: FoodRoute.self) { route in
            switch route {
            case let .dish(restaurantID, itemID): DishDetailView(dependencies: dependencies, restaurantID: restaurantID, itemID: itemID)
            case .menu(let id): RestaurantMenuView(dependencies: dependencies, restaurantID: id)
            case .orders: OrderTrackingView(dependencies: dependencies)
            }
        }
        .task {
            dependencies.resolver.trackScreen("Food.Menu", parameters: ["restaurantID": restaurantID])
            do {
                restaurant = try await dependencies.service.restaurant(id: restaurantID)
                menu = try await dependencies.service.menu(restaurantID: restaurantID)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
