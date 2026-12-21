import Foundation

/// An async key-value cache for `Codable` values with optional expiry.
public protocol CacheStore: Sendable {
    func value<Value: Codable & Sendable>(forKey key: String, as type: Value.Type) async -> Value?
    func setValue<Value: Codable & Sendable>(_ value: Value, forKey key: String, expiresIn lifetime: TimeInterval?) async
    func removeValue(forKey key: String) async
    func removeAll() async
}

extension CacheStore {
    public func setValue<Value: Codable & Sendable>(_ value: Value, forKey key: String) async {
        await setValue(value, forKey: key, expiresIn: nil)
    }

    /// Returns the cached value, or loads, stores and returns a fresh one.
    public func value<Value: Codable & Sendable>(
        forKey key: String,
        expiresIn lifetime: TimeInterval? = nil,
        orLoad load: @Sendable () async throws -> Value
    ) async throws -> Value {
        if let cached = await value(forKey: key, as: Value.self) {
            return cached
        }
        let fresh = try await load()
        await setValue(fresh, forKey: key, expiresIn: lifetime)
        return fresh
    }
}

/// What the stores persist: the value plus its expiry date.
struct CacheEnvelope<Value: Codable>: Codable {
    let expiresAt: Date?
    let value: Value

    func isExpired(now: Date) -> Bool {
        expiresAt.map { $0 <= now } ?? false
    }
}
