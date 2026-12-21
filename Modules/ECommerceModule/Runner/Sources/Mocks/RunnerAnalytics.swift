import ModuleKit
import SwiftUI

/// Analytics events the module sent while running, newest first.
@MainActor
final class RunnerEventLog: ObservableObject {
    @Published private(set) var events: [ModuleKitAnalyticsEvent] = []

    func append(_ event: ModuleKitAnalyticsEvent) {
        events.insert(event, at: 0)
    }
}

/// Mock analytics provider: prints every event and keeps it for the Runner tab.
struct RunnerAnalytics: ModuleKitAnalyticsProvider {
    let log: RunnerEventLog

    func log(_ event: ModuleKitAnalyticsEvent) {
        print("📊 [\(event.module.rawValue)] \(event.category.rawValue) \(event.name) \(event.parameters)")
        Task { @MainActor in log.append(event) }
    }
}
