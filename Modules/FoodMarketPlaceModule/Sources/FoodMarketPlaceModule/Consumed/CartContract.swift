import Foundation
import ModuleKit

// FoodMarketPlaceModule's mirror of CartModule's contract (CartModule/Sources/CartModule/
// Contract/CartContract.swift): adding a dish, the badge count and the cart screen.
//
// `CartItemModel` is sent to Cart, so it carries every field Cart requires.

extension ModuleIdentifier {
    static let cart: ModuleIdentifier = "CartModule"
}

enum CartModuleLogicProviders: String, LogicProviderApis {
    case addToCart
    case itemCount

    static let moduleIdentifier: ModuleIdentifier = .cart

    var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .addToCart: AddToCartModuleModel.self
        case .itemCount: Int.self
        }
    }

    var requiredAdditionalDataKeys: [String] {
        self == .addToCart ? [DataKeys.item] : []
    }

    var additionalDataTypes: [String: any ModuleKitModel.Type] {
        self == .addToCart ? [DataKeys.item: CartItemModel.self] : [:]
    }

    enum DataKeys {
        /// `CartItemModel`
        static let item = "cart.item"
    }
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

/// Output of `.addToCart`: the dish screen shows the message.
struct AddToCartModuleModel: ModuleKitModel, Hashable {
    let message: String
}

enum CartModulePresentations: String, PresentationProviderApis {
    case cart

    static let moduleIdentifier: ModuleIdentifier = .cart
}

extension ModuleKitEvent.Name {
    static let cartDidChange: Self = "cart.didChange"
}
