import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 2: change the quantity of one item or remove it.
struct CartItemEditorView: View {
    @EnvironmentObject private var router: Router
    @State private var item: CartItemModel?
    @State private var quantity = 1

    let dependencies: CartDependencies
    let itemID: String

    var body: some View {
        Form {
            if let item {
                Section {
                    HStack(spacing: 16) {
                        Image(systemName: item.systemImage)
                            .font(.largeTitle)
                            .foregroundStyle(.orange)
                            .frame(width: 72, height: 72)
                            .background(RoundedRectangle(cornerRadius: 16).fill(Color.orange.opacity(0.12)))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title).font(.title3.bold())
                            Text(item.subtitle).foregroundStyle(.secondary)
                            Text("From \(dependencies.resolver.descriptor(for: item.source)?.displayName ?? item.source.rawValue)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Quantity") {
                    Stepper(value: $quantity, in: 1...99) {
                        LabeledContent("\(quantity) × \(item.unitPrice.money())", value: (item.unitPrice * Decimal(quantity)).money())
                    }
                    .onChange(of: quantity) { newValue in
                        Task { await update(quantity: newValue) }
                    }
                }

                Section {
                    Button("Remove from cart", role: .destructive) {
                        Task {
                            _ = try? await dependencies.removeItems.removeItems(using: [CartKeys.itemIDs: [item.id]])
                            router.pop()
                        }
                    }
                }
            } else {
                Text("This item is no longer in your cart.").foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .moduleInlineNavigationTitle("Edit item")
        .task {
            dependencies.resolver.trackScreen("Cart.ItemEditor")
            let cart = await dependencies.fetchCart.fetchCart()
            item = cart.items.first { $0.id == itemID }
            quantity = item?.quantity ?? 1
        }
    }

    private func update(quantity: Int) async {
        guard let item, quantity != item.quantity else { return }
        let cart = try? await dependencies.updateQuantity.updateQuantity(using: [
            CartKeys.itemID: item.id,
            CartKeys.quantity: quantity,
        ])
        self.item = cart?.items.first { $0.id == itemID }
    }
}
