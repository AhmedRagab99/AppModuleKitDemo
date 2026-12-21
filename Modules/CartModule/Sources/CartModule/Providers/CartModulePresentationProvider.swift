import Foundation
import ModuleKit
import SwiftUI

/// Screens and deep links of CartModule.
struct CartModulePresentationProvider: ModuleKitPresentationProvider, ModuleKitDeepLinkProvider {
    let dependencies: CartDependencies

    var entryScreen: CartModulePresentations { .cart }

    @MainActor
    func makeView(for screen: CartModulePresentations) -> AnyView {
        switch screen {
        case .cart: AnyView(CartView(dependencies: dependencies))
        case .checkoutReview: AnyView(CheckoutReviewView(dependencies: dependencies))
        }
    }

    var supportedDeepLinks: [URL] {
        [ModuleKitDeepLink.url("cart"), ModuleKitDeepLink.url("cart", "checkout")]
    }

    func destination(for url: URL) -> ModuleKitDestination? {
        guard url.scheme == ModuleKitDeepLink.scheme, url.host == "cart" else { return nil }
        if ModuleKitDeepLink.pathSegments(of: url).first == "checkout" {
            return ModuleKitDestination(CartModulePresentations.checkoutReview)
        }
        return ModuleKitDestination(CartModulePresentations.cart)
    }
}

/// The cart card on the home dashboard.
struct CartModuleWidgetProvider: ModuleKitWidgetProvider {
    let dependencies: CartDependencies

    var widgetOrder: Int { 20 }

    @MainActor
    func makeWidget() -> AnyView {
        AnyView(CartWidgetView(dependencies: dependencies))
    }
}
