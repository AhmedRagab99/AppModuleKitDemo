import Foundation
import ModuleKit
import SwiftUI

typealias ECommerceKeys = ECommerceModuleLogicProviders.DataKeys

/// ECommerceModule's implementation of `ECommerceModuleLogicProviders`.
struct ECommerceModuleKitLogicProviderImpl: ModuleKitLogicProvider {
    let dependencies: ECommerceDependencies

    func execute(
        for providers: [ECommerceModuleLogicProviders],
        using additionalData: ModuleKitAdditionalData
    ) async throws -> ModuleKitLogicResult<ECommerceModuleLogicProviders> {
        var result = ModuleKitLogicResult<ECommerceModuleLogicProviders>()
        for provider in providers {
            switch provider {
            case .featuredProducts:
                result[provider] = try await dependencies.catalog.featured()
            case .productDetails:
                result[provider] = try await dependencies.catalog.product(id: additionalData.value(for: ECommerceKeys.productID))
            case .searchProducts:
                result[provider] = try await dependencies.catalog.search(additionalData.value(for: ECommerceKeys.query))
            }
        }
        return result
    }
}

/// Screens and deep links of ECommerceModule.
/// Reacts to app-wide events broadcast by other modules.
struct ECommerceModuleLifecycleProvider: ModuleKitLifecycleProvider {
    let dependencies: ECommerceDependencies

    func handle(_ event: ModuleKitEvent) async {
        if event.name == .cachesDidClear {
            await dependencies.catalog.reset()
        }
    }
}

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
