import LoginModule
import ModuleKit
import NavigationModule
import SwiftUI

/// Runs LoginModule on its own, with mock providers around it.
@main
struct LoginRunnerApp: App {
    @StateObject private var runner = LoginRunner()

    var body: some Scene {
        WindowGroup {
            LoginRunnerView(runner: runner)
        }
    }
}

/// The runner is the caller side of the registry, like the Application.
@MainActor
final class LoginRunner: ObservableObject {
    static let id: ModuleIdentifier = "LoginRunner"

    let registry = ModuleRegistry(host: LoginRunner.id)
    let eventLog = RunnerEventLog()
    @Published private(set) var isReady = false
    @Published private(set) var failure: String?

    var resolver: any ModuleKitResolver { registry.rootResolver }

    func start() async {
        guard !isReady, failure == nil else { return }
        do {
            // 1. The runner's own (mock) providers: analytics and feature flags.
            try await registry.registerModule(.host("Login Runner", id: Self.id), for: [
                RunnerAnalytics(log: eventLog),
                RunnerFeatureFlags(),
            ])
            // 2. The module under development. In memory, so every launch starts signed out.
            try await registry.registerModule(
                LoginModule.descriptor,
                for: LoginModule.makeProviders(resolver: registry.resolver(for: .login), configuration: .inMemory)
            )
            // 3. A mock consumer that uses Login exactly like the other modules do.
            try await registry.registerModule(MockConsumerModule.self)
            isReady = true
        } catch {
            failure = error.localizedDescription
        }
    }
}

struct LoginRunnerView: View {
    @ObservedObject var runner: LoginRunner

    var body: some View {
        if runner.isReady {
            TabView {
                ModuleNavigationContainer(resolver: runner.resolver) {
                    ModuleKitDestination.entry(of: .login).makeView(resolver: runner.resolver)
                }
                .tabItem { Label("Login", systemImage: "person.crop.circle") }

                ModuleNavigationContainer(resolver: runner.resolver) {
                    ModuleKitDestination(MockConsumerScreens.playground).makeView(resolver: runner.resolver)
                }
                .tabItem { Label("Consumer", systemImage: "puzzlepiece.extension") }

                ModuleNavigationContainer(resolver: runner.resolver) {
                    RunnerEventsView(log: runner.eventLog)
                }
                .tabItem { Label("Events", systemImage: "list.bullet.rectangle") }
            }
        } else if let failure = runner.failure {
            ModuleUnavailableView(module: LoginRunner.id, message: failure)
        } else {
            ProgressView("Registering modules…")
                .task { await runner.start() }
        }
    }
}
