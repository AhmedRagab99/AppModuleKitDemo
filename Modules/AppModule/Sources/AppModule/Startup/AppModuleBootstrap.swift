import ModuleKit
import os
import SwiftUI

/// Starts the super-app: creates the registry, registers every module, then shows the shell.
///
/// The Application creates it once, in its `init`, with the feature modules it ships:
/// ```swift
/// AppModuleBootstrap(modules: [LoginModule.self, CartModule.self, ECommerceModule.self, ...])
/// ```
/// AppModule never imports those modules. It receives their entry types and registers
/// them through ModuleKit's `registerModule`, so each module builds its providers with a
/// resolver scoped to itself. From then on modules reach each other only through the
/// registry: Cart runs ECommerce's `featuredProducts`, ECommerce runs Cart's `addToCart`.
@MainActor
public final class AppModuleBootstrap: ObservableObject {
    public enum Phase: Equatable {
        case starting
        case ready
        case failed(String)
    }

    @Published public private(set) var phase: Phase = .starting

    /// The registry the Application owns.
    public let registry: ModuleRegistry
    /// The feature modules to register, in order. AppModule registers itself after them.
    public let modules: [any ModuleKitModule.Type]
    private let hostProviders: [any ModuleKitProvider]
    private var didStart = false

    /// - Parameters:
    ///   - modules: the feature modules the Application ships.
    ///   - hostProviders: providers supplied by the Application itself (analytics, flags...).
    public init(
        modules: [any ModuleKitModule.Type],
        hostProviders: [any ModuleKitProvider] = [ConsoleAnalyticsProvider()],
        registry: ModuleRegistry = ModuleRegistry(host: .application)
    ) {
        self.modules = modules
        self.hostProviders = hostProviders
        self.registry = registry
    }

    /// The Application's view of the registry (calls are attributed to `.application`).
    public var resolver: any ModuleKitResolver { registry.rootResolver }

    /// Registers everything once. Safe to call from `.task`, which may run more than once.
    public func start() async {
        guard !didStart else { return }
        didStart = true
        do {
            try await registerModules()
            phase = .ready
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    /// The registration sequence. Order does not matter for correctness: each module
    /// resolves the others lazily, when it calls them.
    private func registerModules() async throws {
        // 1. Providers supplied by the Application itself.
        try await registry.registerModule(.host(), for: hostProviders)
        // 2. Every feature module.
        for module in modules {
            try await registry.registerModule(module)
        }
        // 3. The shell, which builds its tabs, widgets and launcher from the registry.
        try await registry.registerModule(AppModule.self)

        #if DEBUG
        checkContracts()
        #endif
        resolver.broadcast(.appDidLaunch)
    }

    /// Each module calls the others through its own mirror of their contracts. During
    /// development, report any mirror that no longer matches the module it calls.
    private func checkContracts() {
        let logger = Logger(subsystem: "dev.appmodulekit.app", category: "Contracts")
        for module in modules + [AppModule.self] {
            for problem in resolver.verifyContracts(usedBy: module).problems {
                logger.fault("Contract mismatch: \(problem, privacy: .public)")
            }
        }
    }
}

/// The Application's root view: a progress view while modules register, then the shell.
public struct AppModuleRootView: View {
    @ObservedObject private var bootstrap: AppModuleBootstrap

    public init(bootstrap: AppModuleBootstrap) {
        self.bootstrap = bootstrap
    }

    public var body: some View {
        Group {
            switch bootstrap.phase {
            case .starting:
                ProgressView("Starting modules…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .ready:
                ModuleKitDestination(AppModulePresentations.root).makeView(resolver: bootstrap.resolver)
            case .failed(let message):
                ModuleUnavailableView(module: .application, message: message)
            }
        }
        .task { await bootstrap.start() }
    }
}
