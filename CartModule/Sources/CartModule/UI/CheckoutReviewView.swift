import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 3: delivery details from LoginModule, totals, then the order is placed.
struct CheckoutReviewView: View {
    @EnvironmentObject private var router: Router
    @State private var cart: CartSummaryModel = .empty
    @State private var user: LoginUserModel?
    @State private var order: CheckoutCoordinator.Order?
    @State private var errorMessage: String?
    @State private var isPlacing = false

    let dependencies: CartDependencies

    private var resolver: any ModuleKitResolver { dependencies.resolver }

    var body: some View {
        Form {
            if let order {
                confirmation(order)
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
                        Task { await placeOrder() }
                    } label: {
                        HStack {
                            Spacer()
                            if isPlacing { ProgressView() } else { Text("Place order · \(cart.total.money(cart.currencyCode))").bold() }
                            Spacer()
                        }
                    }
                    .disabled(cart.isEmpty || isPlacing)
                } footer: {
                    Text("The delivery details come from LoginModule's currentUser logic, run by name through ModuleKit.")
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
                Label("Sign in from the Account screen to see your delivery address.", systemImage: "person.crop.circle.badge.questionmark")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func confirmation(_ order: CheckoutCoordinator.Order) -> some View {
        Section {
            VStack(spacing: 10) {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 52)).foregroundStyle(.green)
                Text("Order placed").font(.title3.bold())
                Text("\(order.itemCount) items · \(order.total.money(order.currencyCode))")
                    .foregroundStyle(.secondary)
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
        user = try? await resolver.execute(module: "LoginModule", operation: "currentUser").decode(LoginUserModel.self)
    }

    private func placeOrder() async {
        isPlacing = true
        errorMessage = nil
        defer { isPlacing = false }
        switch await CheckoutCoordinator(dependencies: dependencies).checkout() {
        case .placed(let order):
            self.order = order
        case .failed(let message):
            errorMessage = message
        }
        await reload()
    }
}
