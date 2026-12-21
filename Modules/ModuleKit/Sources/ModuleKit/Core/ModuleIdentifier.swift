import Foundation

/// Stable identifier of a module inside the super-app (`"CartModule"`, `"LoginModule"`, ...).
///
/// Identifiers are plain strings so a module can be referenced without importing it.
/// ModuleKit knows no feature module: each module declares its own constant next to its
/// contract (`ModuleIdentifier.cart` lives in CartModule), and a module that calls Cart
/// declares the same string in its mirror of Cart's contract.
public struct ModuleIdentifier: RawRepresentable, Hashable, Comparable, ModuleKitModel,
                                ExpressibleByStringLiteral, CustomStringConvertible {
    public let rawValue: String

    public init(rawValue: String) { self.rawValue = rawValue }
    public init(_ rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { self.rawValue = value }

    public var description: String { rawValue }

    public static func < (lhs: ModuleIdentifier, rhs: ModuleIdentifier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    /// Encoded as a bare string (`"CartModule"`), the same as the contracts' raw values.
    public init(from decoder: Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

extension ModuleIdentifier {
    /// The caller that owns the registry: the Application target or an SPM runner.
    public static let application: ModuleIdentifier = "Application"
}
