import Foundation

/// A value that is allowed to cross a module boundary.
///
/// Logic payloads and responses are `Codable` (they cross as JSON, so the caller decodes the
/// response into its own model) and `Sendable` (so they can travel between concurrency
/// domains). This is the "codable" type from the spec's `ModuleProvidersApisTypes`.
public protocol ModuleKitModel: Codable, Sendable {}

/// Output of APIs that only signal success.
public struct ModuleKitEmptyModel: ModuleKitModel, Hashable {
    public init() {}
}

extension String: ModuleKitModel {}
extension Int: ModuleKitModel {}
extension Double: ModuleKitModel {}
extension Bool: ModuleKitModel {}
extension Decimal: ModuleKitModel {}
extension Date: ModuleKitModel {}
extension UUID: ModuleKitModel {}
extension URL: ModuleKitModel {}
extension Array: ModuleKitModel where Element: ModuleKitModel {}
extension Optional: ModuleKitModel where Wrapped: ModuleKitModel {}
extension Dictionary: ModuleKitModel where Key == String, Value: ModuleKitModel {}

// MARK: - JSON helpers

public enum ModuleKitJSON {
    public static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    public static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    /// Compact JSON with sorted keys, so equal values always give equal strings.
    public static func compactEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    /// `value` as compact, sorted JSON: how two destinations of the same screen compare equal.
    public static func canonicalString(_ value: some Encodable) -> String? {
        guard let data = try? compactEncoder().encode(value) else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    /// Pretty JSON for any boundary value (runners and analytics).
    public static func prettyString(_ value: any ModuleKitModel) -> String {
        func encode<T: Encodable>(_ value: T) -> String {
            guard let data = try? encoder().encode(value) else { return String(describing: value) }
            return String(decoding: data, as: UTF8.self)
        }
        return encode(value)
    }

    /// Decodes `data` as a `T`. A failure names the field: `ModuleKitError.incompatibleModel`
    /// with `context` (`"CartModule.addToCart"`) and the reason (`missing "item.id"`).
    public static func decode<T: Decodable>(_ type: T.Type, from data: Data, context: String) throws -> T {
        do {
            return try decoder().decode(T.self, from: data)
        } catch {
            throw ModuleKitError.incompatibleModel(
                context: context,
                expected: String(reflecting: T.self),
                actual: data.isEmpty ? "no JSON" : "JSON",
                reason: describe(error)
            )
        }
    }

    /// A one-line reason a developer can act on (`missing "total"`).
    private static func describe(_ error: Error) -> String {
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
