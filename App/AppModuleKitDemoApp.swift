import AppModule
import CartModule
import ECommerceModule
import FoodMarketPlaceModule
import LoginModule
import PaymentModule
import SwiftUI
import TelecomModule

/// The Application: the only place that names every feature module.
///
/// It hands the modules to AppModule, which registers them in the ModuleKit registry and
/// shows the shell. Feature modules never import each other; they share logic only through
/// the registry (Cart runs ECommerce's `featuredProducts`, ECommerce runs Cart's `addToCart`).
@main
struct AppModuleKitDemoApp: App {
    @StateObject private var bootstrap: AppModuleBootstrap

    init() {
        // Register modules. Adding a module = add its package in project.yml and a line here.
        let bootstrap = AppModuleBootstrap(modules: [
            LoginModule.self,
            CartModule.self,
            PaymentModule.self,
            ECommerceModule.self,
            FoodMarketPlaceModule.self,
            TelecomModule.self,
        ])
        _bootstrap = StateObject(wrappedValue: bootstrap)
    }

    var body: some Scene {
        WindowGroup {
            AppModuleRootView(bootstrap: bootstrap)
        }
    }
}
