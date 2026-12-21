import SwiftUI

/// The screens a module can show to other modules (its public navigation surface).
///
/// Screens are `Codable`: a module that opens another module's screen declares its own
/// copy of the enum (same cases, same associated values), and the registry converts it to
/// the owner's enum through JSON. Copy the declaration as it is: a `String` enum encodes
/// as `"cart"`, an enum without raw values as `{"cart":{}}`.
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

    /// `true` when `screen` (the provider's own type or a copy of it) is one of its screens.
    public func accepts(_ screen: some PresentationProviderApis) -> Bool {
        ModuleKitCodableBridge.canConvert(screen, to: Screen.self)
    }

    /// Draws `screen` when it is one of this provider's screens, given either as the
    /// provider's own type or as another module's copy of it. `nil` otherwise.
    @MainActor
    public func makeView(converting screen: some PresentationProviderApis) -> AnyView? {
        guard let own = try? ModuleKitCodableBridge.convert(screen, to: Screen.self, context: "") else { return nil }
        return makeView(for: own)
    }
}

// MARK: - Type-erased destination

/// A screen of *any* module, usable as a `NavigationStack` path value.
///
/// It is created from a typed screen (`ModuleKitDestination(CartModulePresentations.cart)`)
/// and resolved through the registry when it is shown, so the pushing module never
/// imports the module that draws the screen. Two destinations are equal when they name
/// the same module and their screens encode to the same JSON, so a module's own screen
/// and another module's copy of it compare equal.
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
