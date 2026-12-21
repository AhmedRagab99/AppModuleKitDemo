import SwiftUI

/// Routing by module id: how a call made with the caller's copy of a contract reaches the
/// owner's implementation.
extension ModuleKitResolver {
    // MARK: Providers of one module

    public func logicProviders(for module: ModuleIdentifier) -> [any ModuleKitLogicProvider] {
        providers(of: (any ModuleKitLogicProvider).self).filter { $0.module.id == module }.map(\.provider)
    }

    public func presentationProviders(for module: ModuleIdentifier) -> [any ModuleKitPresentationProvider] {
        providers(of: (any ModuleKitPresentationProvider).self).filter { $0.module.id == module }.map(\.provider)
    }

    public func journeyProviders(for module: ModuleIdentifier) -> [any ModuleKitJourneyProvider] {
        providers(of: (any ModuleKitJourneyProvider).self).filter { $0.module.id == module }.map(\.provider)
    }

    /// The logic provider of `module` whose contract has every operation in `names`.
    public func logicProvider(for module: ModuleIdentifier, implementing names: [String]) throws -> any ModuleKitLogicProvider {
        let candidates = logicProviders(for: module)
        if let match = candidates.first(where: { provider in names.allSatisfy(provider.implements) }) {
            return match
        }
        guard isRegistered(module) else { throw ModuleKitError.moduleNotRegistered(module) }
        let missing = names.first { name in !candidates.contains { $0.implements(name) } } ?? names.first ?? "logic"
        throw ModuleKitError.providerNotRegistered("\(module.rawValue).\(missing)")
    }

    /// The provider that draws `module`'s entry screen: its first presentation provider.
    public func entryPresentationProvider(for module: ModuleIdentifier) throws -> any ModuleKitPresentationProvider {
        guard let provider = presentationProviders(for: module).first else {
            throw isRegistered(module)
                ? ModuleKitError.providerNotRegistered("\(module.rawValue) screens")
                : ModuleKitError.moduleNotRegistered(module)
        }
        return provider
    }

    // MARK: Screens & journeys

    /// Draws `screen` with the presentation provider of its module, converting the caller's
    /// copy of the screen enum to the owner's.
    @MainActor
    public func makeView<Screen: PresentationProviderApis>(for screen: Screen) throws -> AnyView {
        let module = Screen.moduleIdentifier
        for provider in presentationProviders(for: module) {
            if let view = provider.makeView(converting: screen) { return view }
        }
        guard isRegistered(module) else { throw ModuleKitError.moduleNotRegistered(module) }
        let name = ModuleKitJSON.canonicalString(screen) ?? String(describing: screen)
        throw ModuleKitError.providerNotRegistered("\(module.rawValue) screen \(name)")
    }

    /// Starts `journey` with the journey provider of its module, converting the caller's
    /// copy of the journey enum to the owner's.
    @MainActor
    public func makeJourney<Journey: JourneyProviderApis>(
        _ journey: Journey,
        using additionalData: ModuleKitAdditionalData = [:],
        completion: @escaping @MainActor (ModuleKitJourneyOutcome) -> Void
    ) throws -> AnyView {
        let module = Journey.moduleIdentifier
        for provider in journeyProviders(for: module) {
            if let view = provider.makeJourney(converting: journey, using: additionalData, completion: completion) {
                return view
            }
        }
        guard isRegistered(module) else { throw ModuleKitError.moduleNotRegistered(module) }
        let name = ModuleKitJSON.canonicalString(journey) ?? String(describing: journey)
        throw ModuleKitError.providerNotRegistered("\(module.rawValue) journey \(name)")
    }

    /// `true` when some registered module can start `journey`.
    public func canStart<Journey: JourneyProviderApis>(_ journey: Journey) -> Bool {
        journeyProviders(for: Journey.moduleIdentifier).contains { $0.accepts(journey) }
    }

    /// `true` when some registered module can draw `screen`.
    public func canShow<Screen: PresentationProviderApis>(_ screen: Screen) -> Bool {
        presentationProviders(for: Screen.moduleIdentifier).contains { $0.accepts(screen) }
    }
}
