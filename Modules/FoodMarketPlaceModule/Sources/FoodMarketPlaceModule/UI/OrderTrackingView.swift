import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 4: live tracking of orders created after payment (behind the food.liveTracking flag).
struct OrderTrackingView: View {
    @State private var orders: [FoodOrderModel] = []

    let dependencies: FoodDependencies

    var body: some View {
        List {
            if !dependencies.resolver.isEnabled(.foodLiveTracking) {
                Text("Live tracking is turned off by the food.liveTracking feature flag.").foregroundStyle(.secondary)
            } else if orders.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "takeoutbag.and.cup.and.straw").font(.system(size: 40)).foregroundStyle(.red)
                    Text("No active orders").font(.headline)
                    Text("Pay a cart that contains food and your order appears here.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                ForEach(orders) { order in
                    Section(order.id) {
                        VStack(alignment: .leading, spacing: 10) {
                            Label(order.status.title, systemImage: order.status.systemImage).font(.headline)
                            ProgressView(value: order.status.progress).tint(.red)
                            Text(order.itemsDescription).font(.subheadline)
                            Text("To \(order.deliveryAddress)").font(.caption).foregroundStyle(.secondary)
                            HStack {
                                Text("Arriving around")
                                Text(order.estimatedDelivery, style: .time).bold()
                            }
                            .font(.caption)
                            Text("Paid with receipt \(order.paymentReceiptID)").font(.caption2).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .moduleInlineNavigationTitle("Your orders")
        .task {
            dependencies.resolver.trackScreen("Food.OrderTracking")
            // Poll the demo timeline while the screen is visible.
            while !Task.isCancelled {
                orders = await dependencies.service.activeOrders()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
}

/// Home dashboard card: the live order, or an invitation to order.
struct FoodWidgetView: View {
    @EnvironmentObject private var router: Router
    @State private var order: FoodOrderModel?
    @State private var restaurantCount = 0

    let dependencies: FoodDependencies

    var body: some View {
        Button {
            if order != nil, dependencies.resolver.isEnabled(.foodLiveTracking) {
                router.push(screen: FoodMarketPlaceModulePresentations.orderTracking)
            } else {
                router.push(screen: FoodMarketPlaceModulePresentations.restaurants)
            }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: order?.status.systemImage ?? "fork.knife").font(.title2).foregroundStyle(.red)
                VStack(alignment: .leading, spacing: 2) {
                    Text(order == nil ? "Hungry?" : "Food order").font(.headline)
                    Text(order?.status.title ?? "\(restaurantCount) restaurants deliver to you")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let order {
                    Text(order.estimatedDelivery, style: .time).font(.subheadline.monospacedDigit())
                }
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 18).fill(Color.red.opacity(0.1)))
        }
        .buttonStyle(.plain)
        .task {
            restaurantCount = (try? await dependencies.service.restaurants().count) ?? 0
            while !Task.isCancelled {
                order = await dependencies.service.activeOrders().first
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }
}
