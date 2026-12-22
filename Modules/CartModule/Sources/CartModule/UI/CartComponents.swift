import ModuleKit
import NavigationModule
import SwiftUI

/// Internal navigation of CartModule.
enum CartRoute: Hashable {
    case item(id: String)
    case review
}

extension Decimal {
    func money(_ currencyCode: String = "USD") -> String {
        formatted(.currency(code: currencyCode))
    }
}

struct CartItemRow: View {
    let item: CartItemModel
    /// The shop's details of the item, from ECommerceModule's `productDetails` logic.
    var shopDetails: ECommerceProductModel?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: item.systemImage)
                .font(.title3)
                .foregroundStyle(.orange)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.orange.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title).font(.body.weight(.medium))
                Text("\(item.quantity) × \(item.unitPrice.money())")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let shopDetails {
                    Text("\(shopDetails.category) · \(Image(systemName: "star.fill")) \(shopDetails.rating.formatted(.number.precision(.fractionLength(1))))")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }
            Spacer()
            Text(item.lineTotal.money()).font(.body.monospacedDigit())
        }
        .padding(.vertical, 2)
    }
}

/// A section title with the module its data came from.
struct SourcedHeader: View {
    let title: String
    let module: String
    var prefix = "from"

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Label("\(prefix) \(module)", systemImage: "shippingbox")
                .font(.caption2.weight(.semibold))
                .textCase(nil)
                .foregroundStyle(.orange)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.orange.opacity(0.12)))
        }
    }
}

struct CartTotalsSection: View {
    let cart: CartSummaryModel
    /// The module whose numbers these are, shown in the header when set.
    var source: String?

    var body: some View {
        Section {
            LabeledContent("Subtotal", value: cart.subtotal.money(cart.currencyCode))
            LabeledContent("Delivery", value: cart.deliveryFee == 0 ? "Free" : cart.deliveryFee.money(cart.currencyCode))
            LabeledContent("Tax (8%)", value: cart.tax.money(cart.currencyCode))
            LabeledContent {
                Text(cart.total.money(cart.currencyCode)).bold()
            } label: {
                Text("Total").bold()
            }
        } header: {
            if let source {
                SourcedHeader(title: "Summary", module: source)
            } else {
                Text("Summary")
            }
        }
    }
}

/// Place the order for a signed-in user: the cart is emptied and its total returned.
/// Whether the user is signed in comes from LoginModule's logic, run by name.
@MainActor
struct CheckoutCoordinator {
    struct Order {
        let itemCount: Int
        let total: Decimal
        let currencyCode: String
    }

    enum Result {
        case placed(Order)
        case failed(String)
    }

    let dependencies: CartDependencies

    func checkout() async -> Result {
        let resolver = dependencies.resolver
        let isAuthenticated = (try? await resolver.execute(module: "LoginModule", operation: "isAuthenticated").decode(Bool.self)) ?? false
        guard isAuthenticated else {
            return .failed("Sign in from the Account screen to check out. Your cart stays as it is.")
        }

        let cart = await dependencies.fetchCart.fetchCart()
        guard !cart.isEmpty else { return .failed("Your cart is empty.") }
        _ = await dependencies.clearCart.clearCart()
        resolver.track("cart.checkoutCompleted", parameters: ["itemCount": String(cart.itemCount), "total": "\(cart.total)"])
        return .placed(Order(itemCount: cart.itemCount, total: cart.total, currencyCode: cart.currencyCode))
    }
}
