import Foundation

/// Input passed to logic providers and journeys: `[String: any Sendable]` as in the spec.
///
/// Contracts publish their keys (`CartModuleLogicProviders.DataKeys.item`), and
/// implementations read them with the typed helpers below, which throw descriptive
/// `ModuleKitError`s instead of crashing on a bad cast.
///
/// A caller may pass its own copy of a contract model (ECommerce's `CartItemModel` for
/// `cart.item`): the helpers convert it to the owner's type through `Codable`.
public typealias ModuleKitAdditionalData = [String: any Sendable]

extension Dictionary where Key == String, Value == any Sendable {
    /// Returns the value for `key`, or throws when it is missing or cannot be read as `T`.
    public func value<T>(for key: String, as type: T.Type = T.self) throws -> T {
        guard let raw = self[key] else {
            throw ModuleKitError.missingAdditionalData(key: key, expected: String(describing: T.self))
        }
        if let typed = raw as? T { return typed }
        do {
            return try ModuleKitCodableBridge.convert(raw, to: T.self, context: "additionalData[\"\(key)\"]")
        } catch {
            throw ModuleKitError.invalidAdditionalData(
                key: key,
                expected: String(describing: T.self),
                actual: String(describing: Swift.type(of: raw))
            )
        }
    }

    /// Returns the value for `key` when present and readable as `T`.
    public func optionalValue<T>(for key: String, as type: T.Type = T.self) -> T? {
        guard let raw = self[key] else { return nil }
        if let typed = raw as? T { return typed }
        return try? ModuleKitCodableBridge.convert(raw, to: T.self, context: key)
    }
}
