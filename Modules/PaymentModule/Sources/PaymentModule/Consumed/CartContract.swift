import Foundation
import ModuleKit

// PaymentModule's mirror of CartModule's contract (CartModule/Sources/CartModule/Contract/
// CartContract.swift). This is the spec's example: the payment page runs Cart's
// `addToCart` without importing CartModule.
//
// `CartItemModel` is sent to Cart, so it carries every field Cart requires. The summary
// holds only what the payment page reads.

extension ModuleIdentifier {
    static let cart: ModuleIdentifier = "CartModule"
}

enum CartModuleLogicProviders: String, LogicProviderApis {
    case addToCart
    case removeItems
    case fetchCart
    case clearCart

    static let moduleIdentifier: ModuleIdentifier = .cart

    var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .addToCart: AddToCartModuleModel.self
        case .removeItems: String.self
        case .fetchCart, .clearCart: CartSummaryModel.self
        }
    }

    var requiredAdditionalDataKeys: [String] {
        switch self {
        case .addToCart: [DataKeys.item]
        case .removeItems: [DataKeys.itemIDs]
        default: []
        }
    }

    var additionalDataTypes: [String: any ModuleKitModel.Type] {
        switch self {
        case .addToCart: [DataKeys.item: CartItemModel.self]
        case .removeItems: [DataKeys.itemIDs: [String].self]
        default: [:]
        }
    }

    enum DataKeys {
        /// `CartItemModel`
        static let item = "cart.item"
        /// `[String]`
        static let itemIDs = "cart.itemIDs"
    }
}

struct CartItemModel: ModuleKitModel, Hashable, Identifiable {
    let id: String
    /// The module that added the item.
    let source: ModuleIdentifier
    var title: String
    var subtitle: String
    var unitPrice: Decimal
    var quantity: Int
    var systemImage: String

    init(id: String, source: ModuleIdentifier, title: String, subtitle: String, unitPrice: Decimal, quantity: Int = 1, systemImage: String) {
        self.id = id
        self.source = source
        self.title = title
        self.subtitle = subtitle
        self.unitPrice = unitPrice
        self.quantity = quantity
        self.systemImage = systemImage
    }

    var lineTotal: Decimal { unitPrice * Decimal(quantity) }
}

struct CartSummaryModel: ModuleKitModel, Hashable {
    var items: [CartItemModel]
    var total: Decimal

    var itemCount: Int { items.reduce(0) { $0 + $1.quantity } }
    var isEmpty: Bool { items.isEmpty }

    /// Modules that contributed items, in first-added order.
    var sources: [ModuleIdentifier] {
        var seen = Set<ModuleIdentifier>()
        return items.map(\.source).filter { seen.insert($0).inserted }
    }
}

/// Output of `.addToCart`.
struct AddToCartModuleModel: ModuleKitModel, Hashable {
    let cart: CartSummaryModel
}
