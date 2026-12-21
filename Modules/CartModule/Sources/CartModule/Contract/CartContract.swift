import Foundation
import ModuleKit

// CartModule's public contract: what other modules may ask of it.
//
// ECommerce and FoodMarketPlace add items, Payment reads the total, adds add-ons from the
// payment page and clears the cart after paying, AppModule shows the item count. None of
// them imports CartModule: each keeps a mirror of the parts it uses in its own
// `Consumed/CartContract.swift`, with the same module id, API names and data keys.
// Renaming a case or a key here is a breaking change for those mirrors.

extension ModuleIdentifier {
    public static let cart: ModuleIdentifier = "CartModule"
}

// MARK: - Logic

public enum CartModuleLogicProviders: String, LogicProviderApis {
    case addToCart
    case removeItems
    case fetchCart
    case updateQuantity
    case clearCart
    case itemCount

    public static let moduleIdentifier: ModuleIdentifier = .cart

    public var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .addToCart: AddToCartModuleModel.self
        case .removeItems: String.self
        case .fetchCart, .updateQuantity, .clearCart: CartSummaryModel.self
        case .itemCount: Int.self
        }
    }

    public var requiredAdditionalDataKeys: [String] {
        switch self {
        case .addToCart: [DataKeys.item]
        case .removeItems: [DataKeys.itemIDs]
        case .updateQuantity: [DataKeys.itemID, DataKeys.quantity]
        default: []
        }
    }

    public var additionalDataTypes: [String: any ModuleKitModel.Type] {
        switch self {
        case .addToCart: [DataKeys.item: CartItemModel.self]
        case .removeItems: [DataKeys.itemIDs: [String].self]
        case .updateQuantity: [DataKeys.itemID: String.self, DataKeys.quantity: Int.self]
        default: [:]
        }
    }

    public enum DataKeys {
        /// `CartItemModel`
        public static let item = "cart.item"
        /// `[String]`
        public static let itemIDs = "cart.itemIDs"
        /// `String`
        public static let itemID = "cart.itemID"
        /// `Int` (0 removes the item)
        public static let quantity = "cart.quantity"
    }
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

/// Output of `.addToCart` (the model named in the spec).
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

// MARK: - Events

extension ModuleKitEvent.Name {
    /// payload: `itemCount`, `total`.
    public static let cartDidChange: Self = "cart.didChange"
}

// MARK: - Feature flags

extension ModuleKitFeatureFlag {
    public static let cartExpressCheckout = ModuleKitFeatureFlag(
        key: "cart.expressCheckout",
        title: "Express checkout",
        summary: "Skip the review screen and go straight to payment.",
        owner: .cart,
        defaultValue: false
    )
}

extension ModuleProvidersNameSpace {
    public enum Cart {
        public typealias Logic = CartModuleLogicProviders
        public typealias Screens = CartModulePresentations
    }
}
