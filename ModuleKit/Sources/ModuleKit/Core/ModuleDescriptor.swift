import Foundation

/// Static description of a module, supplied when the module registers.
///
/// Hosts use descriptors to build launchers, tab bars, the module catalog and the feature
/// flag settings without importing the modules themselves.
public struct ModuleDescriptor: ModuleKitModel, Hashable, Identifiable {
    /// Where a host should surface the module's entry screen.
    public enum Placement: String, ModuleKitModel, Hashable {
        /// A top-level tab (iOS) or sidebar item (macOS).
        case tab
        /// Reachable from the home launcher grid only.
        case launcher
        /// Not shown in launchers (shell modules, mocks, host providers).
        case hidden
    }

    public let id: ModuleIdentifier
    public let displayName: String
    public let summary: String
    public let systemImage: String
    public let version: String
    public let placement: Placement
    /// Sort order inside tabs / launchers.
    public let order: Int
    /// Feature flags the module owns. Hosts list them (AppModule's settings screen) and
    /// flag providers may override their default values.
    public let featureFlags: [ModuleKitFeatureFlag]

    public init(
        id: ModuleIdentifier,
        displayName: String,
        summary: String,
        systemImage: String,
        version: String = "1.0.0",
        placement: Placement = .launcher,
        order: Int = 100,
        featureFlags: [ModuleKitFeatureFlag] = []
    ) {
        self.id = id
        self.displayName = displayName
        self.summary = summary
        self.systemImage = systemImage
        self.version = version
        self.placement = placement
        self.order = order
        self.featureFlags = featureFlags
    }
}

extension ModuleDescriptor {
    /// Descriptor for providers supplied by the caller itself (Application or SPM runner).
    public static func host(_ name: String = "Application", id: ModuleIdentifier = .application) -> ModuleDescriptor {
        ModuleDescriptor(
            id: id,
            displayName: name,
            summary: "Providers supplied by the caller that owns the registry.",
            systemImage: "app.badge",
            placement: .hidden,
            order: 1_000
        )
    }
}
