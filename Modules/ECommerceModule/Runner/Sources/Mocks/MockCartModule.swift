import ModuleKit
import SwiftUI

/// Stands in for CartModule in the runner: an in-memory cart with flat pricing.
/// Registered under `"CartModule"`, the owner of the Cart contract.
enum MockCartModule: ModuleKitModule {
    static let descriptor = ModuleDescriptor(
        id: .cart,
        displayName: "Mock Cart",
        summary: "Runner mock: an in-memory cart, no tax or delivery.",
        systemImage: "cart",
        placement: .hidden
    )

    @MainActor
    static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider] {
        let store = MockCartStore(resolver: resolver)
        return [MockCartLogic(store: store), MockCartPresentation(store: store, resolver: resolver)]
    }
}

actor MockCartStore {
    private var items: [CartItemModel] = []
    private let resolver: any ModuleKitResolver

    init(resolver: any ModuleKitResolver) {
        self.resolver = resolver
    }

    var summary: CartSummaryModel {
        let subtotal = items.reduce(Decimal(0)) { $0 + $1.lineTotal }
        return CartSummaryModel(items: items, currencyCode: "USD", total: subtotal)
    }

    func add(_ item: CartItemModel) -> AddToCartModuleModel {
        if let index = items.firstIndex(where: { $0.id == item.id && $0.source == item.source }) {
            items[index].quantity += item.quantity
        } else {
            items.append(item)
        }
        changed()
        return AddToCartModuleModel(addedItem: item, cart: summary, message: "Added \(item.title) to the mock cart.")
    }

    func remove(ids: [String]) -> Int {
        let before = items.count
        items.removeAll { ids.contains($0.id) }
        changed()
        return before - items.count
    }

    func update(id: String, quantity: Int) {
        if quantity <= 0 {
            items.removeAll { $0.id == id }
        } else if let index = items.firstIndex(where: { $0.id == id }) {
            items[index].quantity = quantity
        }
        changed()
    }

    func clear() {
        items.removeAll()
        changed()
    }

    private func changed() {
        resolver.broadcast(.cartDidChange, payload: ["itemCount": String(summary.itemCount)])
    }
}

/// The Cart contract, implemented in memory.
struct MockCartLogic: ModuleKitLogicProvider {
    let store: MockCartStore

    func execute(
        for providers: [CartModuleLogicProviders],
        using additionalData: ModuleKitAdditionalData
    ) async throws -> ModuleKitLogicResult<CartModuleLogicProviders> {
        var result = ModuleKitLogicResult<CartModuleLogicProviders>()
        for provider in providers {
            switch provider {
            case .addToCart:
                result[provider] = await store.add(try additionalData.value(for: CartModuleLogicProviders.DataKeys.item, as: CartItemModel.self))
            case .removeItems:
                let removed = await store.remove(ids: try additionalData.value(for: CartModuleLogicProviders.DataKeys.itemIDs, as: [String].self))
                result[provider] = "Removed \(removed) item(s)."
            case .fetchCart:
                result[provider] = await store.summary
            case .updateQuantity:
                await store.update(
                    id: try additionalData.value(for: CartModuleLogicProviders.DataKeys.itemID, as: String.self),
                    quantity: try additionalData.value(for: CartModuleLogicProviders.DataKeys.quantity, as: Int.self)
                )
                result[provider] = await store.summary
            case .clearCart:
                await store.clear()
                result[provider] = await store.summary
            case .itemCount:
                result[provider] = await store.summary.itemCount
            }
        }
        return result
    }
}

/// The Cart screens ECommerceModule pushes (`CartModulePresentations.cart`).
struct MockCartPresentation: ModuleKitPresentationProvider {
    let store: MockCartStore
    let resolver: any ModuleKitResolver

    var entryScreen: CartModulePresentations { .cart }

    @MainActor
    func makeView(for screen: CartModulePresentations) -> AnyView {
        AnyView(MockCartView(store: store, resolver: resolver))
    }
}

private struct MockCartView: View {
    let store: MockCartStore
    let resolver: any ModuleKitResolver
    @State private var summary = CartSummaryModel.empty

    var body: some View {
        List {
            Section {
                if summary.isEmpty {
                    Text("The mock cart is empty.").foregroundStyle(.secondary)
                }
                ForEach(summary.items, id: \.id) { item in
                    HStack {
                        Image(systemName: item.systemImage).frame(width: 28)
                        VStack(alignment: .leading) {
                            Text(item.title)
                            Text("\(item.quantity) × \(item.unitPrice.formatted(.currency(code: "USD")))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(item.lineTotal.formatted(.currency(code: "USD")))
                    }
                }
            } footer: {
                Text("Runner mock of CartModulePresentations.cart. The real CartModule is not in this project.")
            }
            Section {
                LabeledContent("Total", value: summary.total.formatted(.currency(code: "USD")))
            }
        }
        .navigationTitle("Mock cart")
        .task {
            summary = await store.summary
            for await _ in resolver.events(.cartDidChange) {
                summary = await store.summary
            }
        }
    }
}
