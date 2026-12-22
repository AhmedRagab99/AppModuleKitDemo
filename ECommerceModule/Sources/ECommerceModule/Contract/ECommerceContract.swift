import Foundation
import ModuleKit

// ECommerceModule's public contract: what other modules may ask of it.
//
// Logic: other modules call `resolver.execute(module: "ECommerceModule", operation:, payload:)`
// and decode the JSON response into their own model, with only the fields they read. Operations (payload → response model):
//   featuredProducts                      → [ECommerceProductModel]
//   productDetails  { productID: String } → ECommerceProductModel
//   searchProducts  { query: String }     → [ECommerceProductModel]
// Renaming an operation or a JSON field breaks callers when they run, not when they compile.
//
// Screens are the shop's own: other modules never open them. Hosts show them from the tab,
// deep links, search results and the home widget.

extension ModuleIdentifier {
    public static let eCommerce: ModuleIdentifier = "ECommerceModule"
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
        public typealias Screens = ECommerceModulePresentations
    }
}
