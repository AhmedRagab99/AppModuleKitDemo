import Foundation
import ModuleKit

// CartModule's mirror of ECommerceModule's contract (ECommerceModule/Sources/ECommerceModule/
// Contract/ECommerceContract.swift). CartModule does not import ECommerceModule: it runs
// ECommerce's `featuredProducts` logic through ModuleKit to recommend products, and opens
// the shop's screens. The product model holds only the fields the cart shows.

extension ModuleIdentifier {
    static let eCommerce: ModuleIdentifier = "ECommerceModule"
}

enum ECommerceModuleLogicProviders: String, LogicProviderApis {
    case featuredProducts

    static let moduleIdentifier: ModuleIdentifier = .eCommerce

    var moduleProvidersApisTypes: any ModuleKitModel.Type { [ECommerceProductModel].self }
}

struct ECommerceProductModel: ModuleKitModel, Hashable, Identifiable {
    let id: String
    let name: String
    let brand: String
    let price: Decimal
    let systemImage: String
}

/// Declared like the owner's enum, without a raw type, so both encode the same way.
enum ECommerceModulePresentations: PresentationProviderApis {
    case catalog
    case productDetail(productID: String)

    static let moduleIdentifier: ModuleIdentifier = .eCommerce
}
