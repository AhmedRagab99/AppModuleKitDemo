import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 3: delivery details from LoginModule, totals, then PaymentModule's checkout journey.
struct CheckoutReviewView: View {
    @EnvironmentObject private var router: Router
    @State private var cart: CartSummaryModel = .empty
    @State private var user: LoginUserModel?
    @State private var receipt: PaymentReceiptModel?
    @State private var errorMessage: String?
    @State private var isPaying = false

    let dependencies: CartDependencies

    private var resolver: any ModuleKitResolver { dependencies.resolver }

    var body: some View {
        Form {
            if let receipt {
                confirmation(receipt)
            } else {
                deliverySection

                Section("Items") {
                    ForEach(cart.items) { CartItemRow(item: $0) }
                }

                CartTotalsSection(cart: cart)

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                    }
                }

                Section {
                    Button {
                        Task { await pay() }
                    } label: {
                        HStack {
                            Spacer()
                            if isPaying { ProgressView() } else { Text("Pay \(cart.total.money(cart.currencyCode))").bold() }
                            Spacer()
                        }
                    }
                    .disabled(cart.isEmpty || isPaying)
                } footer: {
                    Text("Payment is handled by PaymentModule, resolved at runtime through ModuleKit.")
                }
            }
        }
        .formStyle(.grouped)
        .moduleInlineNavigationTitle("Checkout")
        .task {
            resolver.trackScreen("Cart.CheckoutReview")
            await reload()
        }
    }

    @ViewBuilder
    private var deliverySection: some View {
        Section("Deliver to") {
            if let user {
                VStack(alignment: .leading, spacing: 2) {
                    Text(user.fullName).bold()
                    Text(user.deliveryAddress).foregroundStyle(.secondary)
                    Text(user.phoneNumber).font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Button {
                    Task {
                        _ = await router.startJourney(
                            LoginModuleJourneys.signIn,
                            using: [LoginModuleJourneys.DataKeys.reason: "Sign in to use your delivery address."]
                        )
                        await reload()
                    }
                } label: {
                    Label("Sign in to see your delivery address", systemImage: "person.crop.circle.badge.questionmark")
                }
            }
        }
    }

    private func confirmation(_ receipt: PaymentReceiptModel) -> some View {
        Section {
            VStack(spacing: 10) {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 52)).foregroundStyle(.green)
                Text("Payment successful").font(.title3.bold())
                Text("\(receipt.amount.money(receipt.currencyCode)) paid with \(receipt.methodTitle)")
                    .foregroundStyle(.secondary)
                Text("Receipt \(receipt.id)").font(.caption.monospaced()).foregroundStyle(.secondary)
                Button("Done") { router.popToRoot() }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 6)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
    }

    private func reload() async {
        cart = await dependencies.fetchCart.fetchCart()
        user = try? await resolver.login.currentUser()
    }

    private func pay() async {
        isPaying = true
        errorMessage = nil
        defer { isPaying = false }
        switch await CheckoutCoordinator(resolver: resolver).checkout(using: router) {
        case .paid(let receipt):
            self.receipt = receipt
        case .cancelled:
            break
        case .failed(let message):
            errorMessage = message
        }
        await reload()
    }
}
