import Foundation

/// The registry the caller owns. Thread-safe; lookups are synchronous so SwiftUI views
/// can resolve screens while rendering.
public final class ModuleRegistry: ModuleKitRegistry, @unchecked Sendable {
    struct Entry: Sendable {
        let module: ModuleIdentifier
        let provider: any ModuleKitProvider
    }

    private struct Subscriber {
        let names: Set<ModuleKitEvent.Name>
        let continuation: AsyncStream<ModuleKitEvent>.Continuation
    }

    /// Who owns this registry (`.application`, or a runner's id).
    public let host: ModuleIdentifier

    private let lock = NSLock()
    private var descriptors: [ModuleIdentifier: ModuleDescriptor] = [:]
    private var registrationOrder: [ModuleIdentifier] = []
    private var entries: [Entry] = []
    private var subscribers: [UUID: Subscriber] = [:]

    public init(host: ModuleIdentifier = .application) {
        self.host = host
    }

    /// Resolver attributed to the host (used by the Application / runner itself).
    public var rootResolver: any ModuleKitResolver { resolver(for: host) }

    public func resolver(for module: ModuleIdentifier) -> any ModuleKitResolver {
        ScopedModuleResolver(registry: self, callerModule: module)
    }

    // MARK: Registration

    public func registerModule(_ descriptor: ModuleDescriptor, for providers: [any ModuleKitProvider]) async throws {
        // Validate everything first so a failing registration changes nothing.
        try Self.validate(providers, registeredBy: descriptor.id)
        try locked {
            guard descriptors[descriptor.id] == nil else {
                throw ModuleKitError.moduleAlreadyRegistered(descriptor.id)
            }
            descriptors[descriptor.id] = descriptor
            registrationOrder.append(descriptor.id)
            entries += providers.map { Entry(module: descriptor.id, provider: $0) }
        }

        broadcast(ModuleKitEvent(
            name: .moduleDidRegister,
            source: descriptor.id,
            payload: ["module": descriptor.id.rawValue, "providers": String(providers.count)]
        ))
    }

    /// A module may implement only contracts that name it as their owner, each logic API
    /// name once (calls are routed by module id and API name), and each screen or journey
    /// contract once.
    private static func validate(_ providers: [any ModuleKitProvider], registeredBy module: ModuleIdentifier) throws {
        var apiNames = Set<String>()
        var screenContracts = Set<ObjectIdentifier>()
        var journeyContracts = Set<ObjectIdentifier>()

        for provider in providers {
            if let logic = provider as? any ModuleKitLogicProvider {
                let contract = logic.apiType
                try checkOwner(contract.moduleIdentifier, contract: contract, registeredBy: module)
                for name in contract.apiNames where !apiNames.insert(name).inserted {
                    throw ModuleKitError.duplicateProvider("\(module.rawValue).\(name)")
                }
            }
            if let presentation = provider as? any ModuleKitPresentationProvider {
                let contract = presentation.screenType
                try checkOwner(contract.moduleIdentifier, contract: contract, registeredBy: module)
                guard screenContracts.insert(ObjectIdentifier(contract)).inserted else {
                    throw ModuleKitError.duplicateProvider(String(describing: contract))
                }
            }
            if let journey = provider as? any ModuleKitJourneyProvider {
                let contract = journey.journeyType
                try checkOwner(contract.moduleIdentifier, contract: contract, registeredBy: module)
                guard journeyContracts.insert(ObjectIdentifier(contract)).inserted else {
                    throw ModuleKitError.duplicateProvider(String(describing: contract))
                }
            }
        }
    }

    private static func checkOwner(_ owner: ModuleIdentifier, contract: Any.Type, registeredBy module: ModuleIdentifier) throws {
        guard owner == module else {
            throw ModuleKitError.contractOwnerMismatch(contract: String(describing: contract), owner: owner, registeredBy: module)
        }
    }

    // MARK: Lookups (used by ScopedModuleResolver)

    var registeredModules: [ModuleDescriptor] {
        locked { registrationOrder.compactMap { descriptors[$0] } }
    }

    func providers<Provider: Sendable>(of type: Provider.Type) -> [ModuleKitRegisteredProvider<Provider>] {
        locked {
            entries.compactMap { entry in
                guard let provider = entry.provider as? Provider, let descriptor = descriptors[entry.module] else { return nil }
                return ModuleKitRegisteredProvider(module: descriptor, provider: provider)
            }
        }
    }

    // MARK: Analytics & events

    func record(_ event: ModuleKitAnalyticsEvent) {
        for registered in providers(of: (any ModuleKitAnalyticsProvider).self) {
            registered.provider.log(event)
        }
    }

    func broadcast(_ event: ModuleKitEvent) {
        let listeners = locked { subscribers.values.filter { $0.names.isEmpty || $0.names.contains(event.name) } }
        for listener in listeners {
            listener.continuation.yield(event)
        }
        for registered in providers(of: (any ModuleKitLifecycleProvider).self) {
            let provider = registered.provider
            Task { await provider.handle(event) }
        }
        record(ModuleKitAnalyticsEvent(
            name: event.name.rawValue,
            category: .lifecycle,
            module: event.source,
            parameters: event.payload
        ))
    }

    func events(named names: Set<ModuleKitEvent.Name>) -> AsyncStream<ModuleKitEvent> {
        AsyncStream(bufferingPolicy: .bufferingNewest(16)) { continuation in
            let id = UUID()
            locked { subscribers[id] = Subscriber(names: names, continuation: continuation) }
            continuation.onTermination = { [weak self] _ in
                self?.removeSubscriber(id)
            }
        }
    }

    private func removeSubscriber(_ id: UUID) {
        locked { _ = subscribers.removeValue(forKey: id) }
    }

    // MARK: Lock

    private func locked<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }
}
