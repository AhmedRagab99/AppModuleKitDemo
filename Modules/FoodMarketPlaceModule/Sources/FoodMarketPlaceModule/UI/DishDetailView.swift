import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 3: a dish. "Add to cart" runs CartModule's logic through ModuleKit.
struct DishDetailView: View {
    @EnvironmentObject private var router: Router
    @State private var restaurant: FoodRestaurantModel?
    @State private var dish: FoodMenuItemModel?
    @State private var quantity = 1
    @State private var message: String?
    @State private var errorMessage: String?
    @State private var isAdding = false

    let dependencies: FoodDependencies
    let restaurantID: String
    let itemID: String

    var body: some View {
        Form {
            if let dish, let restaurant {
                Section {
                    VStack(spacing: 10) {
                        FoodIcon(systemImage: dish.systemImage, size: 110)
                        Text(dish.name).font(.title2.bold())
                        Text(dish.summary).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        Text("from \(restaurant.name)").font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                Section {
                    Stepper("Quantity: \(quantity)", value: $quantity, in: 1...10)
                    LabeledContent("Price", value: (dish.price * Decimal(quantity)).money())
                }
                if let message {
                    Section {
                        Label(message, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                        Button("View cart") { router.push(screen: CartModulePresentations.cart) }
                    }
                }
                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                    }
                }
                Section {
                    Button {
                        Task { await add(dish, from: restaurant) }
                    } label: {
                        HStack {
                            Spacer()
                            if isAdding { ProgressView() } else { Text("Add to cart · \((dish.price * Decimal(quantity)).money())").bold() }
                            Spacer()
                        }
                    }
                    .disabled(isAdding || !dependencies.cart.isAvailable)
                } footer: {
                    Text(dependencies.cart.isAvailable ? "Food and shop items share one cart, owned by CartModule." : "CartModule is not registered in this host.")
                }
            } else if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .formStyle(.grouped)
        .moduleInlineNavigationTitle(dish?.name ?? "Dish")
        .task {
            dependencies.resolver.trackScreen("Food.Dish", parameters: ["itemID": itemID])
            do {
                restaurant = try await dependencies.service.restaurant(id: restaurantID)
                dish = try await dependencies.service.menu(restaurantID: restaurantID).first { $0.id == itemID }
                if dish == nil { errorMessage = "This dish is not on the menu anymore." }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func add(_ dish: FoodMenuItemModel, from restaurant: FoodRestaurantModel) async {
        isAdding = true
        message = nil
        errorMessage = nil
        defer { isAdding = false }
        let item = CartItemModel(
            id: "food-\(dish.id)",
            source: .foodMarketPlace,
            title: dish.name,
            subtitle: restaurant.name,
            unitPrice: dish.price,
            quantity: quantity,
            systemImage: dish.systemImage
        )
        do {
            let added: AddToCartModuleModel = try await dependencies.cart.execute(.addToCart, using: [CartModuleLogicProviders.DataKeys.item: item])
            await dependencies.service.notePendingDish("\(quantity)× \(dish.name)")
            message = added.message
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
