import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 2: product details. "Add to cart" runs CartModule's logic through ModuleKit.
struct ProductDetailView: View {
    @EnvironmentObject private var router: Router
    @State private var product: ECommerceProductModel?
    @State private var quantity = 1
    @State private var isAdding = false
    @State private var isWishlisted = false
    @State private var message: String?
    @State private var errorMessage: String?

    let dependencies: ECommerceDependencies
    let productID: String

    private var resolver: any ModuleKitResolver { dependencies.resolver }

    var body: some View {
        ScrollView {
            if let product {
                VStack(alignment: .leading, spacing: 16) {
                    ProductArtwork(systemImage: product.systemImage, size: 200)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(product.brand.uppercased()).font(.caption.bold()).foregroundStyle(.purple)
                        Text(product.name).font(.title.bold())
                        HStack {
                            Text(product.price.money()).font(.title3.monospacedDigit())
                            Spacer()
                            Label(String(format: "%.1f", product.rating), systemImage: "star.fill").foregroundStyle(.orange)
                        }
                    }

                    Text(product.summary).foregroundStyle(.secondary)

                    Stepper("Quantity: \(quantity)", value: $quantity, in: 1...10)

                    Button {
                        Task { await addToCart(product) }
                    } label: {
                        HStack {
                            Spacer()
                            if isAdding { ProgressView() } else { Label("Add to cart", systemImage: "cart.badge.plus").bold() }
                            Spacer()
                        }
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.purple)
                    .disabled(isAdding || !resolver.isRegistered(.cart))

                    if !resolver.isRegistered(.cart) {
                        Text("CartModule is not registered in this host.").font(.footnote).foregroundStyle(.secondary)
                    }

                    if let message {
                        Label(message, systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.subheadline)
                    }
                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red).font(.subheadline)
                    }
                }
                .padding()
            } else if let errorMessage {
                ModuleUnavailableView(module: .eCommerce, message: errorMessage)
            } else {
                ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
            }
        }
        .moduleInlineNavigationTitle(product?.name ?? "Product")
        .toolbar {
            if resolver.isEnabled(.eCommerceWishlist), product != nil {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await toggleWishlist() }
                    } label: {
                        Image(systemName: isWishlisted ? "heart.fill" : "heart")
                    }
                    .tint(.pink)
                }
            }
        }
        .task {
            resolver.trackScreen("ECommerce.ProductDetail", parameters: ["productID": productID])
            do {
                product = try await dependencies.catalog.product(id: productID)
                let session = (try? await resolver.execute(module: "LoginModule", operation: "currentSession").decode(LoginSessionModel.self)) ?? .signedOut
                if let userID = session.user?.id {
                    isWishlisted = await dependencies.catalog.wishlist(userID: userID).contains(productID)
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func addToCart(_ product: ECommerceProductModel) async {
        isAdding = true
        message = nil
        errorMessage = nil
        defer { isAdding = false }
        let item = CartItemModel(
            id: product.id,
            source: .eCommerce,
            title: product.name,
            subtitle: product.brand,
            unitPrice: product.price,
            quantity: quantity,
            systemImage: product.systemImage
        )
        do {
            message = try await resolver.execute(module: "CartModule", operation: "addToCart", payload: ["item": item])
                .decode(AddToCartModuleModel.self).message
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// The wishlist is personal: it needs a signed-in user from LoginModule's logic.
    private func toggleWishlist() async {
        let session = (try? await resolver.execute(module: "LoginModule", operation: "currentSession").decode(LoginSessionModel.self)) ?? .signedOut
        guard session.isAuthenticated, let userID = session.user?.id else {
            errorMessage = "Sign in from the Account screen to save products to your wishlist."
            return
        }
        errorMessage = nil
        isWishlisted = await dependencies.catalog.toggleWishlist(productID: productID, userID: userID)
        resolver.track(isWishlisted ? "ecommerce.wishlisted" : "ecommerce.unwishlisted", parameters: ["productID": productID])
    }
}
