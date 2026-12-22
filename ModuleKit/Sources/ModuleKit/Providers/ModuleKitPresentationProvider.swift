import SwiftUI

/// The screens of one module. Only that module opens them: other modules never name
/// another module's screens. A host shows a module's entry screen (tabs, launchers),
/// and deep links, widgets and search results carry the module's own screens.
///
/// Screens are `Encodable` so a destination can name them (`"cart"`,
/// `{"productDetail":{"productID":"p-1"}}`) for equality and analytics.
public protocol PresentationProviderApis: Codable, Hashable, Sendable {
    static var moduleIdentifier: ModuleIdentifier { get }
}

/// Builds the screens of one `PresentationProviderApis` contract.
public protocol ModuleKitPresentationProvider<Screen>: ModuleKitProvider {
    associatedtype Screen: PresentationProviderApis

    /// The screen shown when a host opens the module from a tab or launcher.
    var entryScreen: Screen { get }

    @MainActor
    func makeView(for screen: Screen) -> AnyView
}

extension ModuleKitPresentationProvider {
    /// Entry view, callable on `any ModuleKitPresentationProvider` without knowing `Screen`.
    @MainActor
    public func makeEntryView() -> AnyView {
        makeView(for: entryScreen)
    }

    public var screenType: any PresentationProviderApis.Type { Screen.self }

    /// Draws `screen` when it is one of this provider's screens, `nil` otherwise.
    @MainActor
    public func makeView(ifOwn screen: some PresentationProviderApis) -> AnyView? {
        guard let own = screen as? Screen else { return nil }
        return makeView(for: own)
    }
}

// MARK: - Type-erased destination

/// A screen of *any* module, usable as a `NavigationStack` path value.
///
/// A module creates it from one of its own screens (`ModuleKitDestination(CartModulePresentations.cart)`)
/// for a deep link, widget or search result, and the host shows it without importing the
/// module: the registry finds the provider when the screen is shown. Two destinations are
/// equal when they name the same module and their screens encode to the same JSON.
public struct ModuleKitDestination: Hashable, Identifiable, @unchecked Sendable {
    public let module: ModuleIdentifier
    /// The screen as compact JSON (`"cart"`, `{"productDetail":{"productID":"p-1"}}`).
    public let screen: String
    public let id: String

    private let build: @MainActor @Sendable (any ModuleKitResolver) throws -> AnyView

    public init<Screen: PresentationProviderApis>(_ screen: Screen) {
        let key = ModuleKitJSON.canonicalString(screen) ?? String(describing: screen)
        self.module = Screen.moduleIdentifier
        self.screen = key
        self.id = "\(Screen.moduleIdentifier.rawValue)/\(key)"
        self.build = { resolver in
            try resolver.makeView(for: screen)
        }
    }

    /// The entry screen of a module identified only by its id.
    public static func entry(of module: ModuleIdentifier) -> ModuleKitDestination {
        ModuleKitDestination(module: module)
    }

    private init(module: ModuleIdentifier) {
        self.module = module
        self.screen = "entry"
        self.id = "\(module.rawValue)/entry"
        self.build = { resolver in
            try resolver.entryPresentationProvider(for: module).makeEntryView()
        }
    }

    /// Resolves the screen, or explains why it cannot be shown in this host.
    @MainActor
    public func makeView(resolver: any ModuleKitResolver) -> AnyView {
        do {
            return try build(resolver)
        } catch {
            return AnyView(ModuleUnavailableView(module: module, error: error))
        }
    }

    public static func == (lhs: ModuleKitDestination, rhs: ModuleKitDestination) -> Bool {
        lhs.module == rhs.module && lhs.screen == rhs.screen
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(module)
        hasher.combine(screen)
    }
}
