import Foundation
import ModuleKit

// CartModule's public contract: what other modules may ask of it.
//
// Logic: other modules call `resolver.execute(module: "CartModule", operation:, payload:)`
// and decode the JSON response into their own model, with only the fields they read. Operations (payload → response model):
//   addToCart      { item: CartItemModel }           → AddToCartModuleModel
//   removeItems    { itemIDs: [String] }             → String
//   fetchCart                                        → CartSummaryModel
//   updateQuantity { itemID: String, quantity: Int } → CartSummaryModel (0 removes the item)
//   clearCart                                        → CartSummaryModel
//   itemCount                                        → Int
// Renaming an operation or a JSON field breaks callers when they run, not when they compile.
//
// Cart's screens are its own: other modules never open them.

extension ModuleIdentifier {
    public static let cart: ModuleIdentifier = "CartModule"
}

// MARK: - Models

public struct CartItemModel: ModuleKitModel, Hashable, Identifiable {
    /// Unique per source module (product id, menu item id...).
    public let id: String
    /// The module that added the item.
    public let source: ModuleIdentifier
    public var title: String
    public var subtitle: String
    public var unitPrice: Decimal
    public var quantity: Int
    public var systemImage: String

    public init(id: String, source: ModuleIdentifier, title: String, subtitle: String, unitPrice: Decimal, quantity: Int = 1, systemImage: String) {
        self.id = id
        self.source = source
        self.title = title
        self.subtitle = subtitle
        self.unitPrice = unitPrice
        self.quantity = quantity
        self.systemImage = systemImage
    }

    public var lineTotal: Decimal { unitPrice * Decimal(quantity) }
}

public struct CartSummaryModel: ModuleKitModel, Hashable {
    public var items: [CartItemModel]
    /// Id of the signed-in user who owns the cart (`nil` for a guest cart).
    public var ownerUserID: String?
    public var currencyCode: String
    public var subtotal: Decimal
    public var deliveryFee: Decimal
    public var tax: Decimal
    public var total: Decimal

    public init(items: [CartItemModel], ownerUserID: String?, currencyCode: String, subtotal: Decimal, deliveryFee: Decimal, tax: Decimal, total: Decimal) {
        self.items = items
        self.ownerUserID = ownerUserID
        self.currencyCode = currencyCode
        self.subtotal = subtotal
        self.deliveryFee = deliveryFee
        self.tax = tax
        self.total = total
    }

    public var itemCount: Int { items.reduce(0) { $0 + $1.quantity } }
    public var isEmpty: Bool { items.isEmpty }

    /// Modules that contributed items, in first-added order.
    public var sources: [ModuleIdentifier] {
        var seen = Set<ModuleIdentifier>()
        return items.map(\.source).filter { seen.insert($0).inserted }
    }

    public static let empty = CartSummaryModel(items: [], ownerUserID: nil, currencyCode: "USD", subtotal: 0, deliveryFee: 0, tax: 0, total: 0)
}

/// Output of `addToCart`.
public struct AddToCartModuleModel: ModuleKitModel, Hashable {
    public let addedItem: CartItemModel
    public let cart: CartSummaryModel
    public let message: String

    public init(addedItem: CartItemModel, cart: CartSummaryModel, message: String) {
        self.addedItem = addedItem
        self.cart = cart
        self.message = message
    }
}

// MARK: - Screens

public enum CartModulePresentations: String, PresentationProviderApis {
    case cart
    case checkoutReview

    public static let moduleIdentifier: ModuleIdentifier = .cart
}

// MARK: - Feature flags

extension ModuleKitFeatureFlag {
    public static let cartExpressCheckout = ModuleKitFeatureFlag(
        key: "cart.expressCheckout",
        title: "Express checkout",
        summary: "Skip the review screen and place the order straight away.",
        owner: .cart,
        defaultValue: false
    )
}

extension ModuleProvidersNameSpace {
    public enum Cart {
        public typealias Screens = CartModulePresentations
    }
}
