import ECommerceModule
import ModuleKit
import NavigationModule
import SwiftUI

/// Runs ECommerceModule on its own. LoginModule and CartModule are not part of this
/// project: the runner registers mocks of their contracts instead, which is all
/// ECommerceModule ever sees of them.
@main
struct ECommerceRunnerApp: App {
    @StateObject private var runner = ECommerceRunner()

    var body: some Scene {
        WindowGroup {
            ECommerceRunnerView(runner: runner)
        }
    }
}

/// The runner is the caller side of the registry, like the Application.
@MainActor
final class ECommerceRunner: ObservableObject {
    static let id: ModuleIdentifier = "ECommerceRunner"

    let registry = ModuleRegistry(host: ECommerceRunner.id)
    let eventLog = RunnerEventLog()
    @Published private(set) var isReady = false
    @Published private(set) var failure: String?

    var resolver: any ModuleKitResolver { registry.rootResolver }

    func start() async {
        guard !isReady, failure == nil else { return }
        do {
            // 1. The runner's own providers.
            try await registry.registerModule(.host("ECommerce Runner", id: Self.id), for: [RunnerAnalytics(log: eventLog)])
            // 2. Mocks of the modules ECommerceModule calls, registered under their real ids.
            try await registry.registerModule(MockLoginModule.self)
            try await registry.registerModule(MockCartModule.self)
            // 3. The module under development, unchanged.
            try await registry.registerModule(ECommerceModule.self)
            isReady = true
        } catch {
            failure = error.localizedDescription
        }
    }
}

struct ECommerceRunnerView: View {
    @ObservedObject var runner: ECommerceRunner

    var body: some View {
        if runner.isReady {
            TabView {
                ModuleNavigationContainer(resolver: runner.resolver) {
                    ModuleKitDestination.entry(of: .eCommerce).makeView(resolver: runner.resolver)
                }
                .tabItem { Label("Shop", systemImage: "bag") }

                ModuleNavigationContainer(resolver: runner.resolver) {
                    RunnerControlsView(runner: runner)
                }
                .tabItem { Label("Runner", systemImage: "wrench.and.screwdriver") }
            }
        } else if let failure = runner.failure {
            ModuleUnavailableView(module: ECommerceRunner.id, message: failure)
        } else {
            ProgressView("Registering modules…")
                .task { await runner.start() }
        }
    }
}

/// Controls for the mocks, plus everything the module reported through analytics.
struct RunnerControlsView: View {
    @EnvironmentObject private var router: Router
    @ObservedObject var runner: ECommerceRunner
    @ObservedObject private var eventLog: RunnerEventLog
    @State private var session: LoginSessionModel = .signedOut
    @State private var cartCount = 0
    @State private var contracts = ModuleKitContractReport()

    init(runner: ECommerceRunner) {
        self.runner = runner
        _eventLog = ObservedObject(wrappedValue: runner.eventLog)
    }

    private var resolver: any ModuleKitResolver { runner.resolver }

    var body: some View {
        List {
            Section {
                ForEach(resolver.registeredModules) { module in
                    LabeledContent(module.displayName, value: module.id.rawValue)
                }
            } header: {
                Text("Registered")
            } footer: {
                Text("Mock Login and Mock Cart are registered under LoginModule and CartModule, the owners of those contracts.")
            }

            Section {
                if contracts.isCompatible {
                    Label("The mocks match every contract ECommerceModule uses", systemImage: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                }
                ForEach(contracts.problems, id: \.self) { problem in
                    Label(problem, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                }
            } header: {
                Text("Contract check")
            } footer: {
                Text("ECommerceModule calls Login and Cart through its own mirrors of their contracts. This checks those mirrors against the mocks.")
            }

            Section("Mock Login") {
                LabeledContent("Session", value: session.user?.fullName ?? "Signed out")
                if session.isAuthenticated {
                    Button("Sign out") { Task { _ = try? await resolver.login.execute(.signOut, as: Bool.self) } }
                } else {
                    Button("Sign in") { Task { _ = await router.startJourney(LoginModuleJourneys.signIn) } }
                }
            }

            Section("Mock Cart") {
                LabeledContent("Items", value: "\(cartCount)")
                Button("Open cart") { router.push(screen: CartModulePresentations.cart) }
                Button("Empty cart", role: .destructive) {
                    Task { _ = try? await resolver.logic(CartModuleLogicProviders.self).execute(.clearCart, as: CartSummaryModel.self) }
                }
            }

            Section("Events (\(eventLog.events.count))") {
                ForEach(eventLog.events.prefix(60)) { event in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.name).font(.subheadline.weight(.semibold))
                        Text("\(event.module.rawValue) · \(event.category.rawValue)").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .moduleNavigationTitle("Runner")
        .task {
            contracts = resolver.verifyContracts(usedBy: ECommerceModule.self)
            await refresh()
            for await _ in resolver.events(.sessionDidChange, .cartDidChange) {
                await refresh()
            }
        }
    }

    private func refresh() async {
        session = await resolver.login.currentSession()
        cartCount = (try? await resolver.logic(CartModuleLogicProviders.self).execute(.itemCount, as: Int.self)) ?? 0
    }
}
