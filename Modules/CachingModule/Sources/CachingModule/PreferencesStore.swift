import Foundation

/// Synchronous storage for small `Codable` settings (feature flag overrides, choices...),
/// backed by `UserDefaults`. Keys are prefixed with a namespace.
///
/// Do not keep secrets here; production code should put tokens in the Keychain.
public final class PreferencesStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let namespace: String

    public init(namespace: String, defaults: UserDefaults = .standard) {
        self.namespace = namespace
        self.defaults = defaults
    }

    public func value<Value: Codable>(forKey key: String, as type: Value.Type = Value.self) -> Value? {
        guard let data = defaults.data(forKey: scoped(key)) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }

    public func set<Value: Codable>(_ value: Value?, forKey key: String) {
        guard let value, let data = try? JSONEncoder().encode(value) else {
            defaults.removeObject(forKey: scoped(key))
            return
        }
        defaults.set(data, forKey: scoped(key))
    }

    /// Removes every key of this namespace.
    public func removeAll() {
        let prefix = scoped("")
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(prefix) {
            defaults.removeObject(forKey: key)
        }
    }

    private func scoped(_ key: String) -> String {
        "AppModuleKit.\(namespace).\(key)"
    }
}
