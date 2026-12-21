import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 4: the signed-in user's wishlist (behind the eCommerce.wishlist flag).
struct WishlistView: View {
    @EnvironmentObject private var router: Router
    @State private var session: LoginSessionModel?
    @State private var products: [ECommerceProductModel] = []

    let dependencies: ECommerceDependencies

    var body: some View {
        List {
            if !dependencies.resolver.isEnabled(.eCommerceWishlist) {
                Text("The wishlist is turned off by the eCommerce.wishlist feature flag.").foregroundStyle(.secondary)
            } else if let session, !session.isAuthenticated {
                Section {
                    Text("Your wishlist is saved to your account.").foregroundStyle(.secondary)
                    Button {
                        Task {
                            _ = await router.startJourney(
                                LoginModuleJourneys.signIn,
                                using: [LoginModuleJourneys.DataKeys.reason: "Sign in to see your wishlist."]
                            )
                            await reload()
                        }
                    } label: {
                        Label("Sign in", systemImage: "person.crop.circle")
                    }
                }
            } else if products.isEmpty {
                Text("Tap the heart on a product to save it here.").foregroundStyle(.secondary)
            } else {
                ForEach(products) { product in
                    Button {
                        router.push(ECommerceRoute.product(id: product.id))
                    } label: {
                        ProductRow(product: product)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .moduleInlineNavigationTitle("Wishlist")
        .navigationDestination(for: ECommerceRoute.self) { route in
            if case .product(let id) = route {
                ProductDetailView(dependencies: dependencies, productID: id)
            }
        }
        .task { dependencies.resolver.trackScreen("ECommerce.Wishlist") }
        .onAppear { Task { await reload() } }
    }

    private func reload() async {
        let session = await dependencies.resolver.login.currentSession()
        self.session = session
        guard let userID = session.user?.id else {
            products = []
            return
        }
        let ids = await dependencies.catalog.wishlist(userID: userID)
        let all = (try? await dependencies.catalog.products()) ?? []
        products = all.filter { ids.contains($0.id) }
    }
}

/// Featured products card on the home dashboard.
struct FeaturedProductsWidget: View {
    @EnvironmentObject private var router: Router
    @State private var featured: [ECommerceProductModel] = []

    let dependencies: ECommerceDependencies

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Featured in the shop", systemImage: "bag.fill").font(.headline).foregroundStyle(.purple)
                Spacer()
                Button("See all") { router.push(screen: ECommerceModulePresentations.catalog) }
                    .font(.subheadline)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(featured) { product in
                        Button {
                            router.push(screen: ECommerceModulePresentations.productDetail(productID: product.id))
                        } label: {
                            ProductCard(product: product).frame(width: 150)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 18).fill(Color.purple.opacity(0.08)))
        .task {
            featured = (try? await dependencies.catalog.featured()) ?? []
        }
    }
}
