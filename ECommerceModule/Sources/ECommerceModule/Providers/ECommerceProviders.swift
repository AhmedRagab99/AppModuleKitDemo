import Foundation
import ModuleKit
import SwiftUI

/// ECommerceModule's logic. Other modules run it with
/// `resolver.execute(module: "ECommerceModule", operation: "featuredProducts")` and decode the
/// response into their own model. The operations are listed in
/// `Contract/ECommerceContract.swift`.
struct ECommerceLogic: ModuleKitLogicContract {
    let dependencies: ECommerceDependencies

    private enum Operation: String {
        case featuredProducts, productDetails, searchProducts
    }

    private struct ProductDetailsInput: Decodable {
        let productID: String
    }

    private struct SearchInput: Decodable {
        let query: String
    }

    func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse {
        guard let known = Operation(rawValue: operation) else {
            throw ModuleKitError.unknownOperation(module: module, operation: operation)
        }
        let context = "\(module).\(operation)"
        let model: any Encodable
        switch known {
        case .featuredProducts:
            model = try await dependencies.catalog.featured()
        case .productDetails:
            let input = try ModuleKitJSON.decode(ProductDetailsInput.self, from: payload, context: context)
            model = try await dependencies.catalog.product(id: input.productID)
        case .searchProducts:
            let input = try ModuleKitJSON.decode(SearchInput.self, from: payload, context: context)
            model = try await dependencies.catalog.search(input.query)
        }
        return try ModuleKitLogicResponse(module: module, model: model)
    }
}

/// Screens and deep links of ECommerceModule.
struct ECommerceModulePresentationProvider: ModuleKitPresentationProvider, ModuleKitDeepLinkProvider {
    let dependencies: ECommerceDependencies

    var entryScreen: ECommerceModulePresentations { .catalog }

    @MainActor
    func makeView(for screen: ECommerceModulePresentations) -> AnyView {
        switch screen {
        case .catalog: AnyView(CatalogView(dependencies: dependencies))
        case .productDetail(let productID): AnyView(ProductDetailView(dependencies: dependencies, productID: productID))
        case .search: AnyView(ProductSearchView(dependencies: dependencies))
        case .wishlist: AnyView(WishlistView(dependencies: dependencies))
        }
    }

    var supportedDeepLinks: [URL] {
        [
            ModuleKitDeepLink.url("ecommerce"),
            ModuleKitDeepLink.url("ecommerce", "product", "p-101"),
            ModuleKitDeepLink.url("ecommerce", "search"),
            ModuleKitDeepLink.url("ecommerce", "wishlist"),
        ]
    }

    func destination(for url: URL) -> ModuleKitDestination? {
        guard url.scheme == ModuleKitDeepLink.scheme, url.host == "ecommerce" else { return nil }
        let segments = ModuleKitDeepLink.pathSegments(of: url)
        switch segments.first {
        case "product" where segments.count > 1:
            return ModuleKitDestination(ECommerceModulePresentations.productDetail(productID: segments[1]))
        case "search":
            return ModuleKitDestination(ECommerceModulePresentations.search)
        case "wishlist":
            return ModuleKitDestination(ECommerceModulePresentations.wishlist)
        default:
            return ModuleKitDestination(ECommerceModulePresentations.catalog)
        }
    }
}

/// Featured products on the home dashboard.
struct ECommerceModuleWidgetProvider: ModuleKitWidgetProvider {
    let dependencies: ECommerceDependencies

    var widgetOrder: Int { 40 }

    @MainActor
    func makeWidget() -> AnyView {
        AnyView(FeaturedProductsWidget(dependencies: dependencies))
    }
}

/// Products in the app-wide search.
struct ECommerceModuleSearchProvider: ModuleKitSearchProvider {
    let dependencies: ECommerceDependencies

    func search(_ query: String) async throws -> [ModuleKitSearchResult] {
        try await dependencies.catalog.search(query).map { product in
            ModuleKitSearchResult(
                id: "ecommerce-\(product.id)",
                module: .eCommerce,
                title: product.name,
                subtitle: "\(product.brand) · \(product.price.money())",
                systemImage: product.systemImage,
                destination: ModuleKitDestination(ECommerceModulePresentations.productDetail(productID: product.id))
            )
        }
    }
}
