import ModuleKit
import SwiftUI

/// Stands in for CartModule in the runner: an in-memory cart with flat pricing.
/// Registered under `"CartModule"`, so ECommerce's Cart calls land here.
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
        [MockCartLogic(store: MockCartStore())]
    }
}

actor MockCartStore {
    private var items: [CartItemModel] = []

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
        return AddToCartModuleModel(addedItem: item, cart: summary, message: "Added \(item.title) to the mock cart.")
    }

    func remove(ids: [String]) -> Int {
        let before = items.count
        items.removeAll { ids.contains($0.id) }
        return before - items.count
    }

    func update(id: String, quantity: Int) {
        if quantity <= 0 {
            items.removeAll { $0.id == id }
        } else if let index = items.firstIndex(where: { $0.id == id }) {
            items[index].quantity = quantity
        }
    }

    func clear() {
        items.removeAll()
    }
}

/// Cart's logic, answered in memory with the same operation names and JSON fields as CartModule.
struct MockCartLogic: ModuleKitLogicContract {
    let store: MockCartStore

    private struct AddToCartInput: Decodable { let item: CartItemModel }
    private struct RemoveItemsInput: Decodable { let itemIDs: [String] }
    private struct UpdateQuantityInput: Decodable { let itemID: String; let quantity: Int }

    func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse {
        let context = "\(module).\(operation)"
        let model: any Encodable
        switch operation {
        case "addToCart":
            model = await store.add(try ModuleKitJSON.decode(AddToCartInput.self, from: payload, context: context).item)
        case "removeItems":
            let removed = await store.remove(ids: try ModuleKitJSON.decode(RemoveItemsInput.self, from: payload, context: context).itemIDs)
            model = "Removed \(removed) item(s)."
        case "fetchCart":
            model = await store.summary
        case "updateQuantity":
            let input = try ModuleKitJSON.decode(UpdateQuantityInput.self, from: payload, context: context)
            await store.update(id: input.itemID, quantity: input.quantity)
            model = await store.summary
        case "clearCart":
            await store.clear()
            model = await store.summary
        case "itemCount":
            model = await store.summary.itemCount
        default:
            throw ModuleKitError.unknownOperation(module: module, operation: operation)
        }
        return try ModuleKitLogicResponse(module: module, model: model)
    }
}
