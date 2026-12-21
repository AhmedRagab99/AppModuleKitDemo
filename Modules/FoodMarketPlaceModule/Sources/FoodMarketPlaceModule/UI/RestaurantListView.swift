import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 1 (entry screen): restaurants near the user's delivery address.
struct RestaurantListView: View {
    @EnvironmentObject private var router: Router
    @State private var restaurants: [FoodRestaurantModel] = []
    @State private var activeOrder: FoodOrderModel?
    @State private var deliveryAddress: String?
    @State private var errorMessage: String?

    let dependencies: FoodDependencies

    var body: some View {
        List {
            Section {
                // Login logic: delivery address of the signed-in user.
                Label(deliveryAddress.map { "Delivering to \($0)" } ?? "Sign in to set your delivery address", systemImage: "mappin.and.ellipse")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if let activeOrder, dependencies.resolver.isEnabled(.foodLiveTracking) {
                Section("Active order") {
                    Button {
                        router.push(FoodRoute.orders)
                    } label: {
                        HStack {
                            Label(activeOrder.status.title, systemImage: activeOrder.status.systemImage)
                            Spacer()
                            Text(activeOrder.estimatedDelivery, style: .time).foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section("Restaurants") {
                if let errorMessage {
                    Label(errorMessage, systemImage: "wifi.exclamationmark").foregroundStyle(.red)
                } else if restaurants.isEmpty {
                    ProgressView().frame(maxWidth: .infinity)
                }
                ForEach(restaurants) { restaurant in
                    Button {
                        router.push(FoodRoute.menu(restaurantID: restaurant.id))
                    } label: {
                        RestaurantRow(restaurant: restaurant)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .moduleNavigationTitle("Food")
        .toolbar {
            ToolbarItem(placement: .primaryAction) { FoodCartButton(dependencies: dependencies) }
        }
        .navigationDestination(for: FoodRoute.self) { route in
            switch route {
            case .menu(let id): RestaurantMenuView(dependencies: dependencies, restaurantID: id)
            case let .dish(restaurantID, itemID): DishDetailView(dependencies: dependencies, restaurantID: restaurantID, itemID: itemID)
            case .orders: OrderTrackingView(dependencies: dependencies)
            }
        }
        .task {
            dependencies.resolver.trackScreen("Food.Restaurants")
            await load()
            for await _ in dependencies.resolver.events(.sessionDidChange, .paymentDidComplete) {
                try? await Task.sleep(for: .milliseconds(200))
                await load()
            }
        }
        .onAppear { Task { activeOrder = await dependencies.service.activeOrders().first } }
    }

    private func load() async {
        deliveryAddress = try? await dependencies.resolver.login.currentUser().deliveryAddress
        activeOrder = await dependencies.service.activeOrders().first
        do {
            restaurants = try await dependencies.service.restaurants()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
