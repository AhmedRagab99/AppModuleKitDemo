import Foundation

/// A value that is allowed to cross a module boundary.
///
/// Every input/output declared by a contract is `Codable` (so it can be logged, cached,
/// mocked from JSON fixtures, sent over the wire, and read by another module's copy of the
/// type) and `Sendable` (so it can travel between concurrency domains). This is the
/// "codable" type from the spec's `ModuleProvidersApisTypes`.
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

    /// `value` as compact, sorted JSON: how two modules' copies of the same screen compare equal.
    public static func canonicalString(_ value: some Encodable) -> String? {
        guard let data = try? compactEncoder().encode(value) else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    /// Pretty JSON for any boundary value (used by the logic playground and analytics).
    public static func prettyString(_ value: any ModuleKitModel) -> String {
        func encode<T: Encodable>(_ value: T) -> String {
            guard let data = try? encoder().encode(value) else { return String(describing: value) }
            return String(decoding: data, as: UTF8.self)
        }
        return encode(value)
    }

    /// Decodes a JSON fixture into the type a contract declares at runtime.
    public static func decode(_ type: any ModuleKitModel.Type, from data: Data) throws -> any ModuleKitModel {
        func decode<T: ModuleKitModel>(_ type: T.Type) throws -> any ModuleKitModel {
            try decoder().decode(T.self, from: data)
        }
        return try decode(type)
    }
}
