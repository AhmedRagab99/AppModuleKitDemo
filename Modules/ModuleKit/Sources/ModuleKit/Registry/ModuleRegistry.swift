import Foundation

/// The registry the caller owns. Thread-safe; lookups are synchronous so SwiftUI views
/// can resolve screens while rendering.
public final class ModuleRegistry: ModuleKitRegistry, @unchecked Sendable {
    struct Entry: Sendable {
        let module: ModuleIdentifier
        let provider: any ModuleKitProvider
    }

    /// Who owns this registry (`.application`, or a runner's id).
    public let host: ModuleIdentifier

    private let lock = NSLock()
    private var descriptors: [ModuleIdentifier: ModuleDescriptor] = [:]
    private var registrationOrder: [ModuleIdentifier] = []
    private var entries: [Entry] = []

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
    }

    /// A module may implement one logic contract (calls are routed by module id), and only
    /// screens that name it as their owner, each screen contract once.
    private static func validate(_ providers: [any ModuleKitProvider], registeredBy module: ModuleIdentifier) throws {
        var hasLogic = false
        var screenContracts = Set<ObjectIdentifier>()

        for provider in providers {
            if provider is any ModuleKitLogicContract {
                guard !hasLogic else { throw ModuleKitError.duplicateProvider("\(module.rawValue) logic") }
                hasLogic = true
            }
            if let presentation = provider as? any ModuleKitPresentationProvider {
                let contract = presentation.screenType
                try checkOwner(contract.moduleIdentifier, contract: contract, registeredBy: module)
                guard screenContracts.insert(ObjectIdentifier(contract)).inserted else {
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

    // MARK: Analytics

    func record(_ event: ModuleKitAnalyticsEvent) {
        for registered in providers(of: (any ModuleKitAnalyticsProvider).self) {
            registered.provider.log(event)
        }
    }

    // MARK: Lock

    private func locked<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }
}
