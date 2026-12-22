import Foundation

/// A feature toggle owned by a module.
///
/// The owner declares it in its contract and lists it in `ModuleDescriptor.featureFlags`,
/// so hosts can show every flag (`resolver.featureFlags`) without knowing the modules.
public struct ModuleKitFeatureFlag: ModuleKitModel, Hashable, Identifiable {
    public let key: String
    public let title: String
    public let summary: String
    public let owner: ModuleIdentifier
    public let defaultValue: Bool

    public var id: String { key }

    public init(key: String, title: String, summary: String, owner: ModuleIdentifier, defaultValue: Bool) {
        self.key = key
        self.title = title
        self.summary = summary
        self.owner = owner
        self.defaultValue = defaultValue
    }

    public static func == (lhs: ModuleKitFeatureFlag, rhs: ModuleKitFeatureFlag) -> Bool { lhs.key == rhs.key }
    public func hash(into hasher: inout Hasher) { hasher.combine(key) }
}

/// Answers whether a flag is on. Return `nil` to defer to the next provider (and finally
/// to `defaultValue`), which lets a remote-config provider override a local one.
public protocol ModuleKitFeatureFlagProvider: ModuleKitProvider {
    func isEnabled(_ flag: ModuleKitFeatureFlag) -> Bool?
}

/// A flag provider whose values can be changed at runtime (the AppModule settings screen).
public protocol ModuleKitMutableFeatureFlagProvider: ModuleKitFeatureFlagProvider {
    func setEnabled(_ isEnabled: Bool, for flag: ModuleKitFeatureFlag)
    func reset()
}
