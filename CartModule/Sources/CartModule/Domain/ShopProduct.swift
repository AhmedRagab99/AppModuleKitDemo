import Foundation
import ModuleKit

// A product as Cart reads it from ECommerceModule's logic, with only the fields the cart
// shows: `featuredProducts` for the recommendations, `productDetails { productID }` for the
// category and rating under each shop item. Cart does not import ECommerceModule.

extension ModuleIdentifier {
    /// The source of the items the shop adds.
    static let eCommerce: ModuleIdentifier = "ECommerceModule"
}

struct ECommerceProductModel: ModuleKitModel, Hashable, Identifiable {
    let id: String
    let name: String
    let brand: String
    let category: String
    let price: Decimal
    let rating: Double
    let systemImage: String
}
