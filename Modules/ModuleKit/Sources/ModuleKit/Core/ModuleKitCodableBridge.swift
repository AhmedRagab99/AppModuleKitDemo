import Foundation

/// Moves a value from one module's copy of a contract type to another's.
///
/// Each module owns its contract: CartModule declares `CartSummaryModel`. PaymentModule
/// cannot import CartModule, so it declares its own `CartSummaryModel` with the fields it
/// reads. Both are `Codable`, so the value crosses the boundary as JSON: encoded with the
/// sender's type and decoded with the receiver's. When both sides use the same type (the
/// owner calling itself, a primitive like `Int`), the value is passed through unchanged.
///
/// Decoding follows the tolerant-reader rule: a copy may leave out fields it does not read,
/// but each field it declares must exist in the sender's value or be optional.
public enum ModuleKitCodableBridge {
    /// Returns `value` as a `T`: unchanged when it already is one, otherwise re-decoded
    /// from its JSON. `context` names the call in errors (`"CartModule.fetchCart"`).
    public static func convert<T>(_ value: Any, to type: T.Type, context: String) throws -> T {
        try convertValue(value, to: T.self, context: context)
    }

    /// `convert(_:to:context:)` for a type known only at runtime (`moduleProvidersApisTypes`).
    public static func convert(_ value: any ModuleKitModel, to type: any ModuleKitModel.Type, context: String) throws -> any ModuleKitModel {
        // Opens the metatype. Calls `convertValue` by name: an inner `convert(_:to:context:)`
        // call would pick this overload again and recurse forever.
        func open<T: ModuleKitModel>(_ type: T.Type) throws -> any ModuleKitModel {
            try convertValue(value, to: T.self, context: context)
        }
        return try open(type)
    }

    private static func convertValue<T>(_ value: Any, to type: T.Type, context: String) throws -> T {
        if let typed = value as? T { return typed }
        guard let target = T.self as? any Decodable.Type else {
            throw mismatch(value, T.self, context: context, reason: "\(String(reflecting: T.self)) is not Decodable")
        }
        guard let encodable = value as? any Encodable else {
            throw mismatch(value, T.self, context: context, reason: "\(String(reflecting: Swift.type(of: value))) is not Encodable")
        }

        func encode<E: Encodable>(_ value: E) throws -> Data {
            try ModuleKitJSON.compactEncoder().encode(value)
        }
        func decode<D: Decodable>(_ type: D.Type, from data: Data) throws -> Any {
            try ModuleKitJSON.decoder().decode(D.self, from: data)
        }

        do {
            let decoded = try decode(target, from: try encode(encodable))
            guard let typed = decoded as? T else {
                throw mismatch(value, T.self, context: context, reason: "decoded \(String(reflecting: Swift.type(of: decoded)))")
            }
            return typed
        } catch let error as ModuleKitError {
            throw error
        } catch {
            throw mismatch(value, T.self, context: context, reason: describe(error))
        }
    }

    /// `true` when `value` can be read as a `T` (used to route screens and journeys).
    public static func canConvert<T>(_ value: Any, to type: T.Type) -> Bool {
        (try? convertValue(value, to: T.self, context: "")) != nil
    }

    // MARK: Errors

    private static func mismatch(_ value: Any, _ target: Any.Type, context: String, reason: String) -> ModuleKitError {
        .incompatibleModel(
            context: context,
            expected: String(reflecting: target),
            actual: String(reflecting: Swift.type(of: value)),
            reason: reason
        )
    }

    /// A one-line reason a developer can act on (`missing "total"`).
    static func describe(_ error: Error) -> String {
        guard let error = error as? DecodingError else { return error.localizedDescription }
        switch error {
        case let .keyNotFound(key, context):
            return "missing \"\(path(context.codingPath + [key]))\""
        case let .typeMismatch(type, context):
            return "\"\(path(context.codingPath))\" is not \(type)"
        case let .valueNotFound(type, context):
            return "\"\(path(context.codingPath))\" has no \(type) value"
        case let .dataCorrupted(context):
            let location = context.codingPath.isEmpty ? "" : " at \"\(path(context.codingPath))\""
            return context.debugDescription + location
        @unknown default:
            return error.localizedDescription
        }
    }

    private static func path(_ keys: [any CodingKey]) -> String {
        guard !keys.isEmpty else { return "value" }
        var path = ""
        for key in keys {
            if let index = key.intValue {
                path += "[\(index)]"
            } else {
                path += path.isEmpty ? key.stringValue : ".\(key.stringValue)"
            }
        }
        return path
    }
}
