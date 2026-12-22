import Foundation
import ModuleKit
import SwiftUI

/// AppModule's logic. The operations are listed in `Contract/AppContract.swift`.
struct AppLogic: ModuleKitLogicContract {
    let dependencies: AppDependencies

    func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse {
        switch operation {
        case "appInfo":
            let info = Bundle.main.infoDictionary ?? [:]
            return try ModuleKitLogicResponse(module: module, model: AppInfoModel(
                appName: info["CFBundleDisplayName"] as? String ?? info["CFBundleName"] as? String ?? "AppModuleKit",
                version: info["CFBundleShortVersionString"] as? String ?? "1.0",
                build: info["CFBundleVersion"] as? String ?? "1",
                registeredModules: dependencies.resolver.registeredModules.map(\.id.rawValue)
            ))
        case "recentActivity":
            let store = dependencies.activity
            return try ModuleKitLogicResponse(module: module, model: await MainActor.run { store.events })
        default:
            throw ModuleKitError.unknownOperation(module: module, operation: operation)
        }
    }
}

/// Screens and deep links of AppModule.
struct AppModulePresentationProvider: ModuleKitPresentationProvider, ModuleKitDeepLinkProvider {
    let dependencies: AppDependencies

    var entryScreen: AppModulePresentations { .root }

    @MainActor
    func makeView(for screen: AppModulePresentations) -> AnyView {
        switch screen {
        case .root: AnyView(AppRootView(dependencies: dependencies))
        case .home: AnyView(HomeView(dependencies: dependencies))
        case .search: AnyView(GlobalSearchView(dependencies: dependencies))
        case .activity: AnyView(ActivityView(dependencies: dependencies))
        case .settings: AnyView(SettingsView(dependencies: dependencies))
        case .moduleCatalog: AnyView(ModuleCatalogView(dependencies: dependencies))
        }
    }

    var supportedDeepLinks: [URL] {
        ["search", "activity", "settings", "modules"].map { ModuleKitDeepLink.url("app", $0) }
    }

    func destination(for url: URL) -> ModuleKitDestination? {
        guard url.scheme == ModuleKitDeepLink.scheme, url.host == "app" else { return nil }
        switch ModuleKitDeepLink.pathSegments(of: url).first {
        case "search": return ModuleKitDestination(AppModulePresentations.search)
        case "activity": return ModuleKitDestination(AppModulePresentations.activity)
        case "settings": return ModuleKitDestination(AppModulePresentations.settings)
        case "modules": return ModuleKitDestination(AppModulePresentations.moduleCatalog)
        default: return ModuleKitDestination(AppModulePresentations.home)
        }
    }
}
