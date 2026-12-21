import ModuleKit
import NavigationModule
import SwiftUI

/// Home dashboard card supplied through `ModuleKitWidgetProvider`.
struct CartWidgetView: View {
    @EnvironmentObject private var router: Router
    @State private var cart: CartSummaryModel = .empty

    let dependencies: CartDependencies

    var body: some View {
        Button {
            router.push(screen: CartModulePresentations.cart)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "cart.fill")
                    .font(.title2)
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Cart").font(.headline)
                    Text(cart.isEmpty ? "Nothing in your cart yet" : "\(cart.itemCount) items from \(cart.sources.count) modules")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !cart.isEmpty {
                    Text(cart.total.money(cart.currencyCode)).font(.headline.monospacedDigit())
                }
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 18).fill(Color.orange.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .task {
            cart = await dependencies.fetchCart.fetchCart()
            for await _ in dependencies.resolver.events(.cartDidChange) {
                cart = await dependencies.fetchCart.fetchCart()
            }
        }
    }
}
