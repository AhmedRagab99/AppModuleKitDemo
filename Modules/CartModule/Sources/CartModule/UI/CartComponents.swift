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
            }
            Spacer()
            Text(item.lineTotal.money()).font(.body.monospacedDigit())
        }
        .padding(.vertical, 2)
    }
}

struct CartTotalsSection: View {
    let cart: CartSummaryModel

    var body: some View {
        Section("Summary") {
            LabeledContent("Subtotal", value: cart.subtotal.money(cart.currencyCode))
            LabeledContent("Delivery", value: cart.deliveryFee == 0 ? "Free" : cart.deliveryFee.money(cart.currencyCode))
            LabeledContent("Tax (8%)", value: cart.tax.money(cart.currencyCode))
            LabeledContent {
                Text(cart.total.money(cart.currencyCode)).bold()
            } label: {
                Text("Total").bold()
            }
        }
    }
}

/// Sign in if needed, then pay the cart with PaymentModule's checkout journey.
/// Neither LoginModule nor PaymentModule is imported: both journeys are resolved through ModuleKit.
@MainActor
struct CheckoutCoordinator {
    enum Result {
        case paid(PaymentReceiptModel)
        case cancelled
        case failed(String)
    }

    let resolver: any ModuleKitResolver

    func checkout(using router: Router) async -> Result {
        if await !resolver.login.isAuthenticated() {
            let login = await router.startJourney(
                LoginModuleJourneys.signIn,
                using: [LoginModuleJourneys.DataKeys.reason: "Sign in to check out. Your cart stays as it is."]
            )
            switch login {
            case .completed: break
            case .cancelled: return .cancelled
            case .failed(let message): return .failed(message)
            }
        }

        let payment = await router.startJourney(PaymentModuleJourneys.checkout)
        switch payment {
        case .completed:
            // Payment completes with its own receipt type; read it as Cart's copy.
            guard let receipt = payment.output(as: PaymentReceiptModel.self) else { return .failed("Unexpected payment result.") }
            resolver.track("cart.checkoutCompleted", parameters: ["receiptID": receipt.id])
            return .paid(receipt)
        case .cancelled:
            return .cancelled
        case .failed(let message):
            return .failed(message)
        }
    }
}
