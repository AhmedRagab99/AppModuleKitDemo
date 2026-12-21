import CachingModule
import Foundation
import ModuleKit

/// Public entry point of AppModule, the shell that hosts every other module.
///
/// The Application shows `AppModulePresentations.root` and the shell builds its tabs,
/// widgets and launcher from the registry. It never imports a feature module.
public enum AppModule: ModuleKitModule {
    public static let descriptor = ModuleDescriptor(
        id: .app,
        displayName: "Home",
        summary: "The shell: tabs, home dashboard, search, activity, settings and module catalog.",
        systemImage: "house",
        placement: .hidden,
        order: 0
    )

    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider] {
        makeProviders(resolver: resolver, preferences: PreferencesStore(namespace: "AppModule.flags"))
    }

    /// Same as `makeProviders(resolver:)` with custom flag storage (tests).
    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver, preferences: PreferencesStore) -> [any ModuleKitProvider] {
        let dependencies = AppDependencies(
            resolver: resolver,
            activity: ActivityStore(),
            featureFlags: FeatureFlagStore(preferences: preferences, resolver: resolver)
        )
        return [
            AppModuleKitLogicProviderImpl(dependencies: dependencies),
            AppModulePresentationProvider(dependencies: dependencies),
            ActivityFeedAnalyticsProvider(store: dependencies.activity),
            dependencies.featureFlags,
        ]
    }
}

struct AppDependencies: Sendable {
    let resolver: any ModuleKitResolver
    let activity: ActivityStore
    let featureFlags: FeatureFlagStore
}
