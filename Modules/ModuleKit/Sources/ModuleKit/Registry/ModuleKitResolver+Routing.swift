import SwiftUI

/// Screen routing by module id. Logic calls are routed in `Contracts/LogicContract.swift`.
extension ModuleKitResolver {
    // MARK: Providers of one module

    public func presentationProviders(for module: ModuleIdentifier) -> [any ModuleKitPresentationProvider] {
        providers(of: (any ModuleKitPresentationProvider).self).filter { $0.module.id == module }.map(\.provider)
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

    // MARK: Screens

    /// Draws `screen` with the presentation provider of its module.
    @MainActor
    public func makeView<Screen: PresentationProviderApis>(for screen: Screen) throws -> AnyView {
        let module = Screen.moduleIdentifier
        for provider in presentationProviders(for: module) {
            if let view = provider.makeView(ifOwn: screen) { return view }
        }
        guard isRegistered(module) else { throw ModuleKitError.moduleNotRegistered(module) }
        let name = ModuleKitJSON.canonicalString(screen) ?? String(describing: screen)
        throw ModuleKitError.providerNotRegistered("\(module.rawValue) screen \(name)")
    }
}
