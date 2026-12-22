import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 1 (entry screen): the catalog.
struct CatalogView: View {
    @EnvironmentObject private var router: Router
    @State private var products: [ECommerceProductModel] = []
    @State private var selectedCategory: String?
    @State private var greeting = "Welcome"
    @State private var errorMessage: String?

    let dependencies: ECommerceDependencies

    private var categories: [String] {
        Array(Set(products.map(\.category))).sorted()
    }

    private var visibleProducts: [ECommerceProductModel] {
        products.filter { selectedCategory == nil || $0.category == selectedCategory }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(greeting).font(.title2.bold())
                    Text("Everything you add lands in the shared cart.").foregroundStyle(.secondary)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        CategoryChip(title: "All", isSelected: selectedCategory == nil) { selectedCategory = nil }
                        ForEach(categories, id: \.self) { category in
                            CategoryChip(title: category, isSelected: selectedCategory == category) { selectedCategory = category }
                        }
                    }
                }

                if let errorMessage {
                    Label(errorMessage, systemImage: "wifi.exclamationmark").foregroundStyle(.red)
                }
                if products.isEmpty && errorMessage == nil {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                    ForEach(visibleProducts) { product in
                        Button {
                            router.push(ECommerceRoute.product(id: product.id))
                        } label: {
                            ProductCard(product: product)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding()
        }
        .moduleNavigationTitle("Shop")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    router.push(ECommerceRoute.search)
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                if dependencies.resolver.isEnabled(.eCommerceWishlist) {
                    Button {
                        router.push(ECommerceRoute.wishlist)
                    } label: {
                        Image(systemName: "heart")
                    }
                }
                CartCountBadge(dependencies: dependencies)
            }
        }
        .navigationDestination(for: ECommerceRoute.self) { route in
            switch route {
            case .product(let id): ProductDetailView(dependencies: dependencies, productID: id)
            case .search: ProductSearchView(dependencies: dependencies)
            case .wishlist: WishlistView(dependencies: dependencies)
            }
        }
        .task {
            // Runs each time the screen appears, so a sign-in elsewhere updates the greeting.
            dependencies.resolver.trackScreen("ECommerce.Catalog")
            await load()
        }
        .refreshable {
            await dependencies.catalog.clearCachedProducts()
            await load()
        }
    }

    private func load() async {
        await loadGreeting()
        do {
            products = try await dependencies.catalog.products()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Login logic: personalized greeting.
    private func loadGreeting() async {
        let resolver = dependencies.resolver
        let session = (try? await resolver.execute(module: "LoginModule", operation: "currentSession").decode(LoginSessionModel.self)) ?? .signedOut
        greeting = session.user.map { "Hi, \($0.firstName)" } ?? "Welcome to the shop"
    }
}

private struct CategoryChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Capsule().fill(isSelected ? Color.purple : Color.secondary.opacity(0.12)))
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }
}
