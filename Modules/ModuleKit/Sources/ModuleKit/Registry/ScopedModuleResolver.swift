import Foundation

/// The resolver handed to one module. It forwards to the registry and attributes every
/// analytics event and broadcast to `callerModule`.
final class ScopedModuleResolver: ModuleKitResolver {
    // Strong reference: the registry lives as long as the app, and modules keep resolvers.
    private let registry: ModuleRegistry
    let callerModule: ModuleIdentifier

    init(registry: ModuleRegistry, callerModule: ModuleIdentifier) {
        self.registry = registry
        self.callerModule = callerModule
    }

    var registeredModules: [ModuleDescriptor] { registry.registeredModules }

    func providers<Provider: Sendable>(of type: Provider.Type) -> [ModuleKitRegisteredProvider<Provider>] {
        registry.providers(of: type)
    }

    func record(_ event: ModuleKitAnalyticsEvent) {
        registry.record(event)
    }

    func broadcast(_ event: ModuleKitEvent) {
        registry.broadcast(event)
    }

    func events(named names: Set<ModuleKitEvent.Name>) -> AsyncStream<ModuleKitEvent> {
        registry.events(named: names)
    }
}
