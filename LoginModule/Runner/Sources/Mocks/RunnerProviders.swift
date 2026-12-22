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

/// Mock analytics provider: prints every event and keeps it for the Events tab.
struct RunnerAnalytics: ModuleKitAnalyticsProvider {
    let log: RunnerEventLog

    func log(_ event: ModuleKitAnalyticsEvent) {
        print("📊 [\(event.module.rawValue)] \(event.category.rawValue) \(event.name) \(event.parameters)")
        Task { @MainActor in log.append(event) }
    }
}

/// Mock feature flags: every flag keeps its default value.
struct RunnerFeatureFlags: ModuleKitFeatureFlagProvider {
    func isEnabled(_ flag: ModuleKitFeatureFlag) -> Bool? { nil }
}

struct RunnerEventsView: View {
    @ObservedObject var log: RunnerEventLog

    var body: some View {
        List {
            if log.events.isEmpty {
                Text("Sign in or use the consumer tab; events appear here.").foregroundStyle(.secondary)
            }
            ForEach(log.events) { event in
                VStack(alignment: .leading, spacing: 2) {
                    Text(event.name).font(.subheadline.weight(.semibold))
                    Text("\(event.module.rawValue) · \(event.category.rawValue)").font(.caption).foregroundStyle(.secondary)
                    if !event.parameters.isEmpty {
                        Text(event.parameters.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " "))
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Events")
    }
}
