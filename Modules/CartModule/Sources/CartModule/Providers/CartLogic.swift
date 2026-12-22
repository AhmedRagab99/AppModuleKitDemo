import Foundation
import ModuleKit

/// CartModule's logic. Other modules run it with
/// `resolver.execute(module: "CartModule", operation: "addToCart", payload: ["item": item])`
/// and decode the response into their own copy of the model. The operations are listed in
/// `Contract/CartContract.swift`.
struct CartLogic: ModuleKitLogicContract {
    let dependencies: CartDependencies

    private enum Operation: String {
        case addToCart, removeItems, fetchCart, updateQuantity, clearCart, itemCount
    }

    private struct AddToCartInput: Decodable {
        let item: CartItemModel
    }

    private struct RemoveItemsInput: Decodable {
        let itemIDs: [String]
    }

    private struct UpdateQuantityInput: Decodable {
        let itemID: String
        let quantity: Int
    }

    func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse {
        guard let known = Operation(rawValue: operation) else {
            throw ModuleKitError.unknownOperation(module: module, operation: operation)
        }
        let context = "\(module).\(operation)"
        let model: any Encodable
        switch known {
        case .addToCart:
            let input = try ModuleKitJSON.decode(AddToCartInput.self, from: payload, context: context)
            model = try await dependencies.addToCart.addToCart(input.item)
        case .removeItems:
            let input = try ModuleKitJSON.decode(RemoveItemsInput.self, from: payload, context: context)
            model = await dependencies.removeItems.removeItems(ids: input.itemIDs)
        case .fetchCart:
            model = await dependencies.fetchCart.fetchCart()
        case .updateQuantity:
            let input = try ModuleKitJSON.decode(UpdateQuantityInput.self, from: payload, context: context)
            model = try await dependencies.updateQuantity.updateQuantity(itemID: input.itemID, quantity: input.quantity)
        case .clearCart:
            model = await dependencies.clearCart.clearCart()
        case .itemCount:
            model = await dependencies.fetchCart.fetchCart().itemCount
        }
        return try ModuleKitLogicResponse(module: module, model: model)
    }
}
