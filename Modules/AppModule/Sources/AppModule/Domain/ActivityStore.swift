import CachingModule
import Foundation
import ModuleKit

/// The in-app activity feed: every analytics event of every module, newest first.
@MainActor
final class ActivityStore: ObservableObject {
    @Published private(set) var events: [ModuleKitAnalyticsEvent] = []

    private let limit: Int

    init(limit: Int = 300) {
        self.limit = limit
    }

    func append(_ event: ModuleKitAnalyticsEvent) {
        events.insert(event, at: 0)
        if events.count > limit {
            events.removeLast(events.count - limit)
        }
    }

    func clear() {
        events.removeAll()
    }
}

/// AppModule supplies an analytics provider too: it feeds the activity screen.
/// Several analytics providers can be registered; the registry sends events to all.
struct ActivityFeedAnalyticsProvider: ModuleKitAnalyticsProvider {
    let store: ActivityStore

    func log(_ event: ModuleKitAnalyticsEvent) {
        Task { @MainActor in store.append(event) }
    }
}

/// Feature flag overrides chosen in settings, stored with CachingModule's `PreferencesStore`.
final class FeatureFlagStore: ModuleKitMutableFeatureFlagProvider, @unchecked Sendable {
    private let preferences: PreferencesStore
    private let resolver: any ModuleKitResolver

    init(preferences: PreferencesStore, resolver: any ModuleKitResolver) {
        self.preferences = preferences
        self.resolver = resolver
    }

    func isEnabled(_ flag: ModuleKitFeatureFlag) -> Bool? {
        preferences.value(forKey: flag.key, as: Bool.self)
    }

    func setEnabled(_ isEnabled: Bool, for flag: ModuleKitFeatureFlag) {
        preferences.set(isEnabled, forKey: flag.key)
        resolver.broadcast(.featureFlagsDidChange, payload: ["flag": flag.key, "isEnabled": String(isEnabled)])
    }

    func reset() {
        preferences.removeAll()
        resolver.broadcast(.featureFlagsDidChange, payload: ["flag": "*"])
    }
}
