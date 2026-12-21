import Foundation
import ModuleKit

// ECommerceModule's public contract: what other modules may ask of it.
//
// Cart opens the catalog from an empty cart; AppModule searches and deep links into the
// product screens through the shell. A module that uses these keeps a mirror of the parts
// it needs in its own `Consumed/ECommerceContract.swift`, with the same module id, API
// names and data keys. Renaming a case or a key here is a breaking change for those
// mirrors.

extension ModuleIdentifier {
    public static let eCommerce: ModuleIdentifier = "ECommerceModule"
}

public enum ECommerceModuleLogicProviders: String, LogicProviderApis {
    case featuredProducts
    case productDetails
    case searchProducts

    public static let moduleIdentifier: ModuleIdentifier = .eCommerce

    public var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .featuredProducts, .searchProducts: [ECommerceProductModel].self
        case .productDetails: ECommerceProductModel.self
        }
    }

    public var requiredAdditionalDataKeys: [String] {
        switch self {
        case .productDetails: [DataKeys.productID]
        case .searchProducts: [DataKeys.query]
        case .featuredProducts: []
        }
    }

    public var additionalDataTypes: [String: any ModuleKitModel.Type] {
        switch self {
        case .productDetails: [DataKeys.productID: String.self]
        case .searchProducts: [DataKeys.query: String.self]
        case .featuredProducts: [:]
        }
    }

    public enum DataKeys {
        /// `String`
        public static let productID = "eCommerce.productID"
        /// `String`
        public static let query = "eCommerce.query"
    }
}

public struct ECommerceProductModel: ModuleKitModel, Hashable, Identifiable {
    public let id: String
    public let name: String
    public let brand: String
    public let category: String
    public let price: Decimal
    public let rating: Double
    public let summary: String
    public let systemImage: String
    public let isFeatured: Bool

    public init(id: String, name: String, brand: String, category: String, price: Decimal, rating: Double, summary: String, systemImage: String, isFeatured: Bool) {
        self.id = id
        self.name = name
        self.brand = brand
        self.category = category
        self.price = price
        self.rating = rating
        self.summary = summary
        self.systemImage = systemImage
        self.isFeatured = isFeatured
    }
}

public enum ECommerceModulePresentations: PresentationProviderApis {
    case catalog
    case productDetail(productID: String)
    case search
    case wishlist

    public static let moduleIdentifier: ModuleIdentifier = .eCommerce
}

// MARK: - Feature flags

extension ModuleKitFeatureFlag {
    public static let eCommerceWishlist = ModuleKitFeatureFlag(
        key: "eCommerce.wishlist",
        title: "Wishlist",
        summary: "Let shoppers save products to a wishlist.",
        owner: .eCommerce,
        defaultValue: true
    )
}

extension ModuleProvidersNameSpace {
    public enum ECommerce {
        public typealias Logic = ECommerceModuleLogicProviders
        public typealias Screens = ECommerceModulePresentations
    }
}
