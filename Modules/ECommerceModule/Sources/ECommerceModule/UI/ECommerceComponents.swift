import ModuleKit
import NavigationModule
import SwiftUI

/// Internal navigation of ECommerceModule.
enum ECommerceRoute: Hashable {
    case product(id: String)
    case search
    case wishlist
}

extension Decimal {
    func money(_ currencyCode: String = "USD") -> String {
        formatted(.currency(code: currencyCode))
    }
}

struct ProductArtwork: View {
    let systemImage: String
    var size: CGFloat = 56

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.5))
            .foregroundStyle(.purple)
            .frame(maxWidth: .infinity, minHeight: size, maxHeight: size)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.purple.opacity(0.1)))
    }
}

struct ProductCard: View {
    let product: ECommerceProductModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ProductArtwork(systemImage: product.systemImage, size: 96)
            Text(product.name).font(.subheadline.weight(.semibold)).lineLimit(1)
            HStack {
                Text(product.price.money()).font(.subheadline.monospacedDigit())
                Spacer()
                Label(String(format: "%.1f", product.rating), systemImage: "star.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.secondary.opacity(0.2)))
        .contentShape(Rectangle())
    }
}

struct ProductRow: View {
    let product: ECommerceProductModel

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: product.systemImage)
                .font(.title3)
                .foregroundStyle(.purple)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.purple.opacity(0.1)))
            VStack(alignment: .leading, spacing: 2) {
                Text(product.name)
                Text("\(product.brand) · \(product.category)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(product.price.money()).monospacedDigit()
        }
        .contentShape(Rectangle())
    }
}

/// Toolbar button that shows the cart count from CartModule and opens CartModule's screen.
struct CartToolbarButton: View {
    @EnvironmentObject private var router: Router
    @State private var count = 0

    let dependencies: ECommerceDependencies

    var body: some View {
        Button {
            router.push(screen: CartModulePresentations.cart)
        } label: {
            Image(systemName: count > 0 ? "cart.fill" : "cart")
                .overlay(alignment: .topTrailing) {
                    if count > 0 {
                        Text("\(count)")
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .padding(4)
                            .background(Circle().fill(.red))
                            .offset(x: 10, y: -10)
                    }
                }
        }
        .disabled(!dependencies.cart.isAvailable)
        .task {
            await refresh()
            for await _ in dependencies.resolver.events(.cartDidChange) {
                await refresh()
            }
        }
    }

    private func refresh() async {
        count = (try? await dependencies.cart.execute(.itemCount, as: Int.self)) ?? 0
    }
}
