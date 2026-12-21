import ModuleKit
import NavigationModule
import SwiftUI

@MainActor
final class CartViewModel: ObservableObject {
    @Published private(set) var cart: CartSummaryModel = .empty
    @Published private(set) var recommendations: [ECommerceProductModel] = []
    @Published private(set) var isLoading = true
    @Published var message: String?

    let dependencies: CartDependencies

    init(dependencies: CartDependencies) {
        self.dependencies = dependencies
    }

    var resolver: any ModuleKitResolver { dependencies.resolver }

    func reload() async {
        cart = await dependencies.fetchCart.fetchCart()
        isLoading = false
        // ECommerce logic, called from Cart through ModuleKit.
        recommendations = await dependencies.recommendations.recommendations()
    }

    func add(_ product: ECommerceProductModel) async {
        do {
            message = try await dependencies.recommendations.add(product).message
        } catch {
            message = error.localizedDescription
        }
    }

    func remove(_ item: CartItemModel) async {
        message = try? await dependencies.removeItems.removeItems(using: [CartKeys.itemIDs: [item.id]])
        await reload()
    }

    func moduleName(_ module: ModuleIdentifier) -> String {
        resolver.descriptor(for: module)?.displayName ?? module.rawValue
    }
}

/// Screen 1 (entry screen): every item from every module, grouped by the module that added it.
struct CartView: View {
    @EnvironmentObject private var router: Router
    @StateObject private var model: CartViewModel
    @State private var checkoutMessage: String?

    init(dependencies: CartDependencies) {
        _model = StateObject(wrappedValue: CartViewModel(dependencies: dependencies))
    }

    var body: some View {
        List {
            if model.isLoading {
                ProgressView().frame(maxWidth: .infinity)
            } else if model.cart.isEmpty {
                emptyState
            } else {
                ForEach(model.cart.sources, id: \.self) { source in
                    Section(model.moduleName(source)) {
                        ForEach(model.cart.items.filter { $0.source == source }) { item in
                            Button {
                                router.push(CartRoute.item(id: item.id))
                            } label: {
                                CartItemRow(item: item)
                            }
                            .buttonStyle(.plain)
                            .swipeActions {
                                Button("Remove", role: .destructive) {
                                    Task { await model.remove(item) }
                                }
                            }
                        }
                    }
                }

                CartTotalsSection(cart: model.cart)

                Section {
                    Button {
                        Task { await checkout() }
                    } label: {
                        Label(
                            model.resolver.isEnabled(.cartExpressCheckout) ? "Express checkout" : "Review & checkout",
                            systemImage: "creditcard"
                        )
                        .frame(maxWidth: .infinity)
                        .bold()
                    }
                } footer: {
                    if let checkoutMessage { Text(checkoutMessage) }
                }
            }

            if !model.isLoading, !model.recommendations.isEmpty {
                recommendations
            }
        }
        .moduleNavigationTitle("Cart")
        .navigationDestination(for: CartRoute.self) { route in
            switch route {
            case .item(let id):
                CartItemEditorView(dependencies: model.dependencies, itemID: id)
            case .review:
                CheckoutReviewView(dependencies: model.dependencies)
            }
        }
        .task {
            model.resolver.trackScreen("Cart.Cart")
            await model.reload()
            // Items added from ECommerce, Food or the payment page show up immediately.
            for await _ in model.resolver.events(.cartDidChange) {
                await model.reload()
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        Section {
            VStack(spacing: 10) {
                Image(systemName: "cart").font(.system(size: 44)).foregroundStyle(.orange)
                Text("Your cart is empty").font(.headline)
                Text("Add products from the shop or dishes from a restaurant.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
        // Cross-module navigation: screens of other modules, resolved through ModuleKit.
        if model.resolver.isRegistered(.eCommerce) {
            Button {
                router.push(screen: ECommerceModulePresentations.catalog)
            } label: {
                Label("Browse the shop", systemImage: "bag")
            }
        }
        if model.resolver.isRegistered(.foodMarketPlace) {
            Button {
                router.push(screen: FoodMarketPlaceModulePresentations.restaurants)
            } label: {
                Label("Order food", systemImage: "fork.knife")
            }
        }
    }

    /// Featured products from ECommerceModule's logic. Tapping one opens ECommerce's
    /// product screen; "Add" puts it in the cart.
    private var recommendations: some View {
        Section {
            ForEach(model.recommendations) { product in
                HStack(spacing: 12) {
                    Button {
                        router.push(screen: ECommerceModulePresentations.productDetail(productID: product.id))
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: product.systemImage)
                                .font(.title3)
                                .foregroundStyle(.purple)
                                .frame(width: 44, height: 44)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Color.purple.opacity(0.12)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(product.name).font(.body.weight(.medium))
                                Text("\(product.brand) · \(product.price.money())")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Button("Add") {
                        Task { await model.add(product) }
                    }
                    .buttonStyle(.bordered)
                    .tint(.purple)
                }
            }
        } header: {
            Text("Recommended from the shop")
        } footer: {
            Text(model.message ?? "From ECommerceModule's featuredProducts logic, run by CartModule through ModuleKit.")
        }
    }

    private func checkout() async {
        checkoutMessage = nil
        if model.resolver.isEnabled(.cartExpressCheckout) {
            switch await CheckoutCoordinator(resolver: model.resolver).checkout(using: router) {
            case .paid(let receipt): checkoutMessage = "Paid \(receipt.amount.money(receipt.currencyCode)). Receipt \(receipt.id)."
            case .cancelled: break
            case .failed(let message): checkoutMessage = message
            }
            await model.reload()
        } else {
            router.push(CartRoute.review)
        }
    }
}
