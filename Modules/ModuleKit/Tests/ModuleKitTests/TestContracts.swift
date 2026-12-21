import Foundation
import ModuleKit

// Two copies of the same contracts, as two modules would declare them.
//
// `Owner` is what CartModule / ECommerceModule / PaymentModule declare in their own
// `Contract/` folder. `Mirror` is what a consumer (say PaymentModule) declares in its
// `Consumed/` folder: the same module ids, API names and data keys, and its own models
// with only the fields it reads.

enum Owner {
    static let cart: ModuleIdentifier = "CartModule"
    static let shop: ModuleIdentifier = "ECommerceModule"
    static let payment: ModuleIdentifier = "PaymentModule"

    enum CartLogic: String, LogicProviderApis {
        case addToCart
        case removeItems
        case fetchCart
        case itemCount

        static let moduleIdentifier = Owner.cart

        var moduleProvidersApisTypes: any ModuleKitModel.Type {
            switch self {
            case .addToCart: AddToCartResult.self
            case .removeItems: String.self
            case .fetchCart: CartSummary.self
            case .itemCount: Int.self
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
            [DataKeys.item: CartItem.self, DataKeys.itemIDs: [String].self]
        }

        enum DataKeys {
            static let item = "cart.item"
            static let itemIDs = "cart.itemIDs"
        }
    }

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

    enum PaymentJourneys: String, JourneyProviderApis {
        case checkout
        case directPayment

        static let moduleIdentifier = Owner.payment
    }

    struct Receipt: ModuleKitModel, Hashable {
        let id: String
        let amount: Decimal
        let sources: [ModuleIdentifier]
        let date: Date
    }
}

enum Mirror {
    /// The cases PaymentModule uses, spelled like the owner's.
    enum CartLogic: String, LogicProviderApis {
        case addToCart
        case fetchCart
        case itemCount

        static let moduleIdentifier: ModuleIdentifier = "CartModule"

        var moduleProvidersApisTypes: any ModuleKitModel.Type {
            switch self {
            case .addToCart: AddToCartResult.self
            case .fetchCart: CartSummary.self
            case .itemCount: Int.self
            }
        }

        var requiredAdditionalDataKeys: [String] {
            self == .addToCart ? [DataKeys.item] : []
        }

        var additionalDataTypes: [String: any ModuleKitModel.Type] {
            self == .addToCart ? [DataKeys.item: CartItem.self] : [:]
        }

        enum DataKeys {
            static let item = "cart.item"
        }
    }

    /// A mirror that sends an item without the fields Cart needs.
    enum SloppyCartLogic: String, LogicProviderApis {
        case addToCart
        static let moduleIdentifier: ModuleIdentifier = "CartModule"
        var moduleProvidersApisTypes: any ModuleKitModel.Type { AddToCartResult.self }
        var requiredAdditionalDataKeys: [String] { ["cart.item"] }
        var additionalDataTypes: [String: any ModuleKitModel.Type] { ["cart.item": SloppyItem.self] }
    }

    struct SloppyItem: ModuleKitModel {
        let id: String
        let title: String
    }

    struct CartItem: ModuleKitModel, Hashable {
        let id: String
        let source: ModuleIdentifier
        let title: String
        let unitPrice: Decimal
        var quantity: Int
    }

    /// Only the fields the consumer reads.
    struct CartSummary: ModuleKitModel, Hashable {
        let items: [CartItem]
        let total: Decimal
    }

    struct AddToCartResult: ModuleKitModel, Hashable {
        let cart: CartSummary
        let message: String
    }

    /// A mirror that forgot the owner's required key.
    enum LaxCartLogic: String, LogicProviderApis {
        case addToCart
        static let moduleIdentifier: ModuleIdentifier = "CartModule"
        var moduleProvidersApisTypes: any ModuleKitModel.Type { AddToCartResult.self }
    }

    /// A mirror with an operation the owner does not have.
    enum DriftedCartLogic: String, LogicProviderApis {
        case fetchCart
        case applyCoupon
        static let moduleIdentifier: ModuleIdentifier = "CartModule"
        var moduleProvidersApisTypes: any ModuleKitModel.Type { CartSummary.self }
    }

    /// A mirror whose model needs a field the owner never sends.
    enum StrictCartLogic: String, LogicProviderApis {
        case fetchCart
        static let moduleIdentifier: ModuleIdentifier = "CartModule"
        var moduleProvidersApisTypes: any ModuleKitModel.Type { StrictSummary.self }
    }

    struct StrictSummary: ModuleKitModel {
        let total: Decimal
        let loyaltyPoints: Int
    }

    enum TelecomLogic: String, LogicProviderApis {
        case lineBalance
        static let moduleIdentifier: ModuleIdentifier = "TelecomModule"
        var moduleProvidersApisTypes: any ModuleKitModel.Type { Decimal.self }
    }

    /// Declared exactly like the owner (no raw type), with the cases the consumer opens.
    enum ShopScreens: PresentationProviderApis {
        case productDetail(productID: String)
        case compare
        static let moduleIdentifier: ModuleIdentifier = "ECommerceModule"
    }

    enum PaymentJourneys: String, JourneyProviderApis {
        case checkout
        case refund
        static let moduleIdentifier: ModuleIdentifier = "PaymentModule"
    }

    struct Receipt: ModuleKitModel, Hashable {
        let id: String
        let amount: Decimal
    }
}

extension Mirror.CartItem {
    static let sample = Mirror.CartItem(id: "p-1", source: "ECommerceModule", title: "Headphones", unitPrice: 99, quantity: 1)
}

/// A consumer module that declares the contracts it uses, like CartModule or PaymentModule.
enum ConsumerModule: ModuleKitModule {
    static let descriptor = ModuleDescriptor(id: "ConsumerModule", displayName: "Consumer", summary: "", systemImage: "person")

    static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider] { [] }

    static let consumedContracts: [ModuleKitContractUsage] = [
        .logic(Mirror.CartLogic.self),
        .logic(Mirror.StrictCartLogic.self),
        .screens([Mirror.ShopScreens.productDetail(productID: "sample")]),
        .journeys([Mirror.PaymentJourneys.checkout, .refund]),
    ]
}
