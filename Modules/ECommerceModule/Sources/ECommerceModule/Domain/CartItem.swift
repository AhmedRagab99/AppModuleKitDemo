import Foundation
import ModuleKit

// What the shop sends to CartModule's logic
// (`resolver.execute(module: "CartModule", operation: "addToCart", payload: ["item": item])`)
// and reads back. ECommerce does not import CartModule.
//
// `CartItemModel` is sent to Cart, so it carries every field Cart requires.

extension ModuleIdentifier {
    static let cart: ModuleIdentifier = "CartModule"
}

struct CartItemModel: ModuleKitModel, Hashable {
    let id: String
    /// The module that added the item.
    let source: ModuleIdentifier
    let title: String
    let subtitle: String
    let unitPrice: Decimal
    let quantity: Int
    let systemImage: String
}

/// Output of `addToCart`: the shop shows the message.
struct AddToCartModuleModel: ModuleKitModel, Hashable {
    let message: String
}
