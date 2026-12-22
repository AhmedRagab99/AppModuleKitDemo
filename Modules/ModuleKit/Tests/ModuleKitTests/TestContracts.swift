import Foundation
import ModuleKit

// The same models as two modules would declare them.
//
// `Owner` is what CartModule and ECommerceModule declare in their own module. `Caller` is
// what a module that calls Cart's logic declares: its own models with only the fields it
// reads. A call needs no shared type: only the module name, the operation name and JSON.

enum Owner {
    static let cart: ModuleIdentifier = "CartModule"
    static let shop: ModuleIdentifier = "ECommerceModule"

    struct CartItem: ModuleKitModel, Hashable {
        let id: String
        let source: ModuleIdentifier
        let title: String
        let unitPrice: Decimal
        var quantity: Int
    }

    struct CartSummary: ModuleKitModel, Hashable {
        var items: [CartItem]
        var ownerUserID: String?
        var currencyCode: String
        var total: Decimal

        static let empty = CartSummary(items: [], ownerUserID: nil, currencyCode: "USD", total: 0)
    }

    struct AddToCartResult: ModuleKitModel, Hashable {
        let addedItem: CartItem
        let cart: CartSummary
        let message: String
    }

    enum ShopScreens: PresentationProviderApis {
        case catalog
        case productDetail(productID: String)
        case search

        static let moduleIdentifier = Owner.shop
    }
}

enum Caller {
    struct CartItem: ModuleKitModel, Hashable {
        let id: String
        let source: ModuleIdentifier
        let title: String
        let unitPrice: Decimal
        var quantity: Int
    }

    /// An item without the fields Cart needs.
    struct SloppyItem: ModuleKitModel {
        let id: String
        let title: String
    }

    /// Only the fields the caller reads.
    struct CartSummary: ModuleKitModel, Hashable {
        let items: [CartItem]
        let total: Decimal
    }

    struct AddToCartResult: ModuleKitModel, Hashable {
        let cart: CartSummary
        let message: String
    }

    /// A model that needs a field the owner never sends.
    struct StrictSummary: ModuleKitModel {
        let total: Decimal
        let loyaltyPoints: Int
    }

    /// Another module's copy of ECommerce's screens: no longer a way to open them.
    enum CopiedShopScreens: PresentationProviderApis {
        case productDetail(productID: String)
        static let moduleIdentifier: ModuleIdentifier = "ECommerceModule"
    }
}

extension Caller.CartItem {
    static let sample = Caller.CartItem(id: "p-1", source: "ECommerceModule", title: "Headphones", unitPrice: 99, quantity: 1)
}
