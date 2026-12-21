import Foundation
import ModuleKit
import SwiftUI

/// AppModule's implementation of `AppModuleLogicProviders`.
struct AppModuleKitLogicProviderImpl: ModuleKitLogicProvider {
    let dependencies: AppDependencies

    func execute(
        for providers: [AppModuleLogicProviders],
        using additionalData: ModuleKitAdditionalData
    ) async throws -> ModuleKitLogicResult<AppModuleLogicProviders> {
        var result = ModuleKitLogicResult<AppModuleLogicProviders>()
        for provider in providers {
            switch provider {
            case .appInfo:
                let info = Bundle.main.infoDictionary ?? [:]
                result[provider] = AppInfoModel(
                    appName: info["CFBundleDisplayName"] as? String ?? info["CFBundleName"] as? String ?? "AppModuleKit",
                    version: info["CFBundleShortVersionString"] as? String ?? "1.0",
                    build: info["CFBundleVersion"] as? String ?? "1",
                    registeredModules: dependencies.resolver.registeredModules.map(\.id.rawValue)
                )
            case .recentActivity:
                let store = dependencies.activity
                result[provider] = await MainActor.run { store.events }
            }
        }
        return result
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
