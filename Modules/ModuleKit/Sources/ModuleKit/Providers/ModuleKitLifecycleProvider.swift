import Foundation

/// Something that happened in the app that other modules may react to.
///
/// Events are broadcast through the resolver (`resolver.broadcast(.cartDidChange)`), so
/// the sender never knows who listens. ModuleKit names only the app-wide events below;
/// each module declares its own event names in its contract (`cart.didChange` lives in
/// CartModule) and listeners declare the names they listen to in their mirrors.
public struct ModuleKitEvent: ModuleKitModel, Hashable, Identifiable {
    public struct Name: RawRepresentable, Hashable, Codable, Sendable, ExpressibleByStringLiteral, CustomStringConvertible {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public init(stringLiteral value: String) { self.rawValue = value }
        public var description: String { rawValue }
    }

    public let id: UUID
    public let name: Name
    /// The module that broadcast the event.
    public let source: ModuleIdentifier
    public let payload: [String: String]
    public let timestamp: Date

    public init(id: UUID = UUID(), name: Name, source: ModuleIdentifier, payload: [String: String] = [:], timestamp: Date = Date()) {
        self.id = id
        self.name = name
        self.source = source
        self.payload = payload
        self.timestamp = timestamp
    }
}

extension ModuleKitEvent.Name {
    // App lifecycle, broadcast by the host.
    public static let appDidLaunch: Self = "app.didLaunch"
    public static let appDidBecomeActive: Self = "app.didBecomeActive"
    public static let appDidEnterBackground: Self = "app.didEnterBackground"
    /// Broadcast by the registry after each successful registration.
    public static let moduleDidRegister: Self = "registry.moduleDidRegister"
    /// Broadcast by the host after a feature flag changes. payload: `flag`, `isEnabled`.
    public static let featureFlagsDidChange: Self = "app.featureFlagsDidChange"
    /// Broadcast by the host after the user cleared cached data.
    public static let cachesDidClear: Self = "app.cachesDidClear"
}

/// Receives every broadcast event in the module's logic layer (views can also listen
/// with `resolver.events(named:)`).
public protocol ModuleKitLifecycleProvider: ModuleKitProvider {
    func handle(_ event: ModuleKitEvent) async
}
