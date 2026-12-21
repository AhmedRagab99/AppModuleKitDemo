import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 3 (`AppModulePresentations.activity`): every analytics event, live.
///
/// AppModule registered an analytics provider, so it receives the events of all modules,
/// including the `.logic` events `ModuleKitLogicClient` records for each cross-module call.
struct ActivityView: View {
    @ObservedObject private var store: ActivityStore
    @State private var category: ModuleKitAnalyticsEvent.Category?

    let dependencies: AppDependencies

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        _store = ObservedObject(wrappedValue: dependencies.activity)
    }

    private var events: [ModuleKitAnalyticsEvent] {
        store.events.filter { category == nil || $0.category == category }
    }

    /// "caller → target" pairs of logic calls between different modules.
    private var crossModuleCalls: [(pair: String, count: Int)] {
        let pairs = store.events.compactMap { event -> String? in
            guard event.category == .logic,
                  let caller = event.parameters["caller"],
                  let target = event.parameters["target"],
                  caller != target else { return nil }
            return "\(short(caller)) → \(short(target))"
        }
        return Dictionary(grouping: pairs, by: { $0 })
            .map { (pair: $0.key, count: $0.value.count) }
            .sorted { ($1.count, $0.pair) < ($0.count, $1.pair) }
    }

    var body: some View {
        List {
            Section {
                Picker("Category", selection: $category) {
                    Text("All").tag(ModuleKitAnalyticsEvent.Category?.none)
                    ForEach(ModuleKitAnalyticsEvent.Category.allCases, id: \.self) { category in
                        Text(Self.title(of: category)).tag(Optional(category))
                    }
                }
            }

            if category == nil || category == .logic, !crossModuleCalls.isEmpty {
                Section {
                    ForEach(crossModuleCalls, id: \.pair) { call in
                        LabeledContent(call.pair, value: "×\(call.count)")
                    }
                } header: {
                    Text("Cross-module calls")
                } footer: {
                    Text("Each call went through a contract in ModuleKit. Neither side imports the other.")
                }
            }

            Section("\(events.count) events") {
                if events.isEmpty {
                    Text("Use the app; events from every module appear here.").foregroundStyle(.secondary)
                }
                ForEach(events) { event in
                    ActivityRow(event: event)
                }
            }
        }
        .moduleNavigationTitle("Activity")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Clear") { store.clear() }
                    .disabled(store.events.isEmpty)
            }
        }
        .task { dependencies.resolver.trackScreen("App.Activity") }
    }

    static func title(of category: ModuleKitAnalyticsEvent.Category) -> String {
        switch category {
        case .screenView: "Screens"
        case .action: "Actions"
        case .logic: "Logic"
        case .journey: "Journeys"
        case .lifecycle: "Lifecycle"
        case .error: "Errors"
        }
    }

    private func short(_ module: String) -> String {
        module.replacingOccurrences(of: "Module", with: "")
    }
}

private struct ActivityRow: View {
    let event: ModuleKitAnalyticsEvent

    private var systemImage: String {
        switch event.category {
        case .screenView: "rectangle.portrait"
        case .action: "hand.tap"
        case .logic: "arrow.left.arrow.right"
        case .journey: "point.topleft.down.curvedto.point.bottomright.up"
        case .lifecycle: "bolt.horizontal"
        case .error: "exclamationmark.triangle"
        }
    }

    private var detail: String {
        if event.category == .logic {
            let caller = event.parameters["caller"] ?? "?"
            let duration = event.parameters["durationMs"].map { " · \($0) ms" } ?? ""
            let status = event.parameters["status"] == "failure" ? " · failed" : ""
            return "called by \(caller)\(duration)\(status)"
        }
        return event.parameters
            .filter { $0.key != "caller" }
            .sorted { $0.key < $1.key }
            .map { "\($0.key): \($0.value)" }
            .joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage)
                .font(.footnote)
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Circle().fill(event.category == .error ? Color.red : ModuleTint.color(for: event.module)))
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(event.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Spacer()
                    Text(event.timestamp.formatted(date: .omitted, time: .standard))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Text(event.module.rawValue).font(.caption).foregroundStyle(ModuleTint.color(for: event.module))
                if !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
