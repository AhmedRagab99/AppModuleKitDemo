/// Base protocol adopted by every provider protocol in ModuleKit.
///
/// `ModuleKitRegistry.registerModule(_:for:)` takes `[any ModuleKitProvider]`: the
/// "array of protocols" from the spec. A single type may adopt several provider
/// protocols (for example presentation + deep links); the registry indexes each one.
public protocol ModuleKitProvider: Sendable {}

/// The public entry point every feature module exposes (`CartModule`, `LoginModule`, ...).
///
/// The caller (Application or SPM runner) only needs this type to register a module:
/// ```swift
/// try await registry.registerModule(CartModule.self)
/// ```
public protocol ModuleKitModule {
    /// Static description used by launchers, tab bars and the module catalog.
    static var descriptor: ModuleDescriptor { get }

    /// Builds every provider the module contributes.
    ///
    /// `resolver` is scoped to this module. Implementations keep it and resolve other
    /// modules' providers lazily, at call time, so registration order never matters
    /// and cycles (Cart ⇄ Payment) are fine.
    @MainActor
    static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider]

    /// The other modules' contracts this module uses through its mirrors (`Consumed/`).
    /// Hosts and tests check them against the registered owners with
    /// `resolver.verifyContracts(usedBy:)`.
    static var consumedContracts: [ModuleKitContractUsage] { get }
}

extension ModuleKitModule {
    public static var consumedContracts: [ModuleKitContractUsage] { [] }
}
