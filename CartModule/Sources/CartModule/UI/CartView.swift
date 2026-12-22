import ModuleKit
import NavigationModule
import SwiftUI

@MainActor
final class CartViewModel: ObservableObject {
    @Published private(set) var cart: CartSummaryModel = .empty
    // Data from other modules, each with the module that answered.
    @Published private(set) var recommendations: FromModule<[ECommerceProductModel]>?
    /// Category and rating of the shop items, keyed by item id.
    @Published private(set) var shopDetails: FromModule<[String: ECommerceProductModel]>?
    @Published private(set) var appInfo: FromModule<AppInfoModel>?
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

        // Other modules' logic, run by name through ModuleKit, all at once.
        let dependencies = dependencies
        let items = cart.items
        async let recommendations = dependencies.recommendations.recommendations()
        async let shopDetails = dependencies.shopDetails.details(for: items)
        async let appInfo = appInfo == nil ? dependencies.appInfo.appInfo() : appInfo
        self.recommendations = await recommendations
        self.shopDetails = await shopDetails
        self.appInfo = await appInfo
    }

    func add(_ product: ECommerceProductModel) async {
        do {
            message = try await dependencies.recommendations.add(product).message
        } catch {
            message = error.localizedDescription
        }
        await reload()
    }

    func remove(_ item: CartItemModel) async {
        message = await dependencies.removeItems.removeItems(ids: [item.id])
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
                    Section {
                        ForEach(model.cart.items.filter { $0.source == source }) { item in
                            Button {
                                router.push(CartRoute.item(id: item.id))
                            } label: {
                                CartItemRow(item: item, shopDetails: model.shopDetails?.model[item.id])
                            }
                            .buttonStyle(.plain)
                            .swipeActions {
                                Button("Remove", role: .destructive) {
                                    Task { await model.remove(item) }
                                }
                            }
                        }
                    } header: {
                        SourcedHeader(title: model.moduleName(source), module: source.rawValue, prefix: "added by")
                    } footer: {
                        if source == .eCommerce, let details = model.shopDetails {
                            Text("Category and rating from \(details.module)'s productDetails logic.")
                        }
                    }
                }

                CartTotalsSection(cart: model.cart, source: ModuleIdentifier.cart.rawValue)

                Section {
                    Button {
                        Task { await checkout() }
                    } label: {
                        Label(
                            model.resolver.isEnabled(.cartExpressCheckout) ? "Express checkout" : "Review & checkout",
                            systemImage: "bag"
                        )
                        .frame(maxWidth: .infinity)
                        .bold()
                    }
                } footer: {
                    if let checkoutMessage { Text(checkoutMessage) }
                }
            }

            if !model.isLoading, let recommendations = model.recommendations, !recommendations.model.isEmpty {
                recommendationsSection(recommendations)
            }

            if let appInfo = model.appInfo {
                aboutTheApp(appInfo)
            }
        }
        .moduleNavigationTitle("Cart · \(ModuleIdentifier.cart.rawValue)")
        .navigationDestination(for: CartRoute.self) { route in
            switch route {
            case .item(let id):
                CartItemEditorView(dependencies: model.dependencies, itemID: id)
            case .review:
                CheckoutReviewView(dependencies: model.dependencies)
            }
        }
        .task {
            // Runs each time the screen appears, so items added from the shop show up.
            model.resolver.trackScreen("Cart.Cart")
            await model.reload()
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        Section {
            VStack(spacing: 10) {
                Image(systemName: "cart").font(.system(size: 44)).foregroundStyle(.orange)
                Text("Your cart is empty").font(.headline)
                Text("Add products from the shop.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
    }

    /// Featured products from ECommerceModule's logic. "Add" puts one in the cart.
    private func recommendationsSection(_ recommendations: FromModule<[ECommerceProductModel]>) -> some View {
        Section {
            ForEach(recommendations.model) { product in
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

                    Button("Add") {
                        Task { await model.add(product) }
                    }
                    .buttonStyle(.bordered)
                    .tint(.purple)
                }
            }
        } header: {
            SourcedHeader(title: "Recommended", module: recommendations.module)
        } footer: {
            Text(model.message ?? "From \(recommendations.module)'s featuredProducts logic, run by CartModule through ModuleKit.")
        }
    }

    /// The app's name and build, from AppModule's `appInfo` logic.
    private func aboutTheApp(_ appInfo: FromModule<AppInfoModel>) -> some View {
        Section {
            LabeledContent("App", value: appInfo.model.appName)
            LabeledContent("Version", value: appInfo.model.version)
            LabeledContent("Build", value: appInfo.model.build)
        } header: {
            SourcedHeader(title: "About this app", module: appInfo.module)
        } footer: {
            Text("From \(appInfo.module)'s appInfo logic, run by CartModule through ModuleKit.")
        }
    }

    private func checkout() async {
        checkoutMessage = nil
        if model.resolver.isEnabled(.cartExpressCheckout) {
            switch await CheckoutCoordinator(dependencies: model.dependencies).checkout() {
            case .placed(let order): checkoutMessage = "Order placed: \(order.total.money(order.currencyCode))."
            case .failed(let message): checkoutMessage = message
            }
            await model.reload()
        } else {
            router.push(CartRoute.review)
        }
    }
}
