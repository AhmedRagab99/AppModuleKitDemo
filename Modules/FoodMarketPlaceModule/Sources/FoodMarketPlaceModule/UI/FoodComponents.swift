import ModuleKit
import NavigationModule
import SwiftUI

/// Internal navigation of FoodMarketPlaceModule.
enum FoodRoute: Hashable {
    case menu(restaurantID: String)
    case dish(restaurantID: String, itemID: String)
    case orders
}

extension Decimal {
    func money(_ currencyCode: String = "USD") -> String {
        formatted(.currency(code: currencyCode))
    }
}

extension FoodOrderModel.Status {
    var title: String {
        switch self {
        case .confirmed: "Order confirmed"
        case .preparing: "Preparing your food"
        case .onTheWay: "On the way"
        case .delivered: "Delivered"
        }
    }

    var systemImage: String {
        switch self {
        case .confirmed: "checkmark.circle"
        case .preparing: "frying.pan"
        case .onTheWay: "bicycle"
        case .delivered: "house"
        }
    }

    var progress: Double {
        Double((Self.allCases.firstIndex(of: self) ?? 0) + 1) / Double(Self.allCases.count)
    }
}

struct FoodIcon: View {
    let systemImage: String
    var size: CGFloat = 48

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.45))
            .foregroundStyle(.red)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.25).fill(Color.red.opacity(0.1)))
    }
}

struct RestaurantRow: View {
    let restaurant: FoodRestaurantModel

    var body: some View {
        HStack(spacing: 12) {
            FoodIcon(systemImage: restaurant.systemImage, size: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text(restaurant.name).font(.headline)
                Text(restaurant.tagline).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                HStack(spacing: 10) {
                    Label(String(format: "%.1f", restaurant.rating), systemImage: "star.fill").foregroundStyle(.orange)
                    Label("\(restaurant.deliveryTimeMinutes) min", systemImage: "clock")
                    Label(restaurant.deliveryFee.money(), systemImage: "bicycle")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}

/// Cart count from CartModule, opening CartModule's screen.
struct FoodCartButton: View {
    @EnvironmentObject private var router: Router
    @State private var count = 0

    let dependencies: FoodDependencies

    var body: some View {
        Button {
            router.push(screen: CartModulePresentations.cart)
        } label: {
            Label(count > 0 ? "\(count)" : "Cart", systemImage: count > 0 ? "cart.fill" : "cart")
        }
        .disabled(!dependencies.cart.isAvailable)
        .task {
            count = (try? await dependencies.cart.execute(.itemCount, as: Int.self)) ?? 0
            for await _ in dependencies.resolver.events(.cartDidChange) {
                count = (try? await dependencies.cart.execute(.itemCount, as: Int.self)) ?? 0
            }
        }
    }
}
