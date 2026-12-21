import Foundation

/// A fast, process-lifetime cache.
public actor InMemoryCacheStore: CacheStore {
    private struct Entry {
        let value: any Sendable
        let expiresAt: Date?
    }

    private var storage: [String: Entry] = [:]
    private let now: @Sendable () -> Date

    public init(now: @escaping @Sendable () -> Date = { Date() }) {
        self.now = now
    }

    public func value<Value: Codable & Sendable>(forKey key: String, as type: Value.Type) -> Value? {
        guard let entry = storage[key] else { return nil }
        if let expiresAt = entry.expiresAt, expiresAt <= now() {
            storage[key] = nil
            return nil
        }
        return entry.value as? Value
    }

    public func setValue<Value: Codable & Sendable>(_ value: Value, forKey key: String, expiresIn lifetime: TimeInterval?) {
        storage[key] = Entry(value: value, expiresAt: lifetime.map { now().addingTimeInterval($0) })
    }

    public func removeValue(forKey key: String) {
        storage[key] = nil
    }

    public func removeAll() {
        storage.removeAll()
    }
}
