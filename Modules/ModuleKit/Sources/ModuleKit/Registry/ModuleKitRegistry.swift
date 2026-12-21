import Foundation

/// The **caller side**: used by the Application and SPM runners to register modules.
///
/// Spec: `func registerModule(for: [protocols]) async throws`, where the array holds every
/// ModuleKit provider protocol a module implements.
public protocol ModuleKitRegistry: AnyObject, Sendable {
    /// Registers all providers supplied by one module.
    func registerModule(_ descriptor: ModuleDescriptor, for providers: [any ModuleKitProvider]) async throws

    /// A resolver whose calls are attributed to `module` (analytics, logic call log).
    func resolver(for module: ModuleIdentifier) -> any ModuleKitResolver
}

extension ModuleKitRegistry {
    /// Lets the module build its providers with its own scoped resolver, then registers them.
    @MainActor
    public func registerModule<Module: ModuleKitModule>(_ module: Module.Type) async throws {
        let resolver = resolver(for: Module.descriptor.id)
        let providers = Module.makeProviders(resolver: resolver)
        try await registerModule(Module.descriptor, for: providers)
    }

    @MainActor
    public func registerModules(_ modules: [any ModuleKitModule.Type]) async throws {
        for module in modules {
            try await registerModule(module)
        }
    }
}

/// A provider found by a fan-out lookup, together with the module that supplied it.
public struct ModuleKitRegisteredProvider<Provider: Sendable>: Sendable {
    public let module: ModuleDescriptor
    public let provider: Provider
}

/// The **module side**: everything a module may ask for. Modules never see the registry.
///
/// Lookups are by module id (`providers(of:)` filtered by module), never by Swift type,
/// because the caller and the owner of a contract each have their own copy of its types.
/// Typed helpers (`logic(_:)`, `makeView(for:)`, `makeJourney(_:using:completion:)`) live
/// in extensions.
public protocol ModuleKitResolver: AnyObject, Sendable {
    /// The module these calls are attributed to.
    var callerModule: ModuleIdentifier { get }

    /// Modules registered so far, in registration order.
    var registeredModules: [ModuleDescriptor] { get }

    /// Every registered provider of a kind: `providers(of: (any ModuleKitWidgetProvider).self)`.
    func providers<Provider: Sendable>(of type: Provider.Type) -> [ModuleKitRegisteredProvider<Provider>]

    /// Sends an analytics event to every analytics provider.
    func record(_ event: ModuleKitAnalyticsEvent)

    /// Delivers an event to every lifecycle provider and event stream.
    func broadcast(_ event: ModuleKitEvent)

    /// Events with one of `names` (all events when empty). The stream ends with the caller's task.
    func events(named names: Set<ModuleKitEvent.Name>) -> AsyncStream<ModuleKitEvent>
}
