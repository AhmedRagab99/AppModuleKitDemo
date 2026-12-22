import Foundation

/// A JSON-file cache stored under `Caches/AppModuleKit/<namespace>/`.
///
/// Each module uses its own namespace, so clearing one module's cache never touches
/// another module's files.
public actor DiskCacheStore: CacheStore {
    public nonisolated let directory: URL
    private let now: @Sendable () -> Date

    /// - Parameters:
    ///   - namespace: Folder name, usually the module name.
    ///   - rootDirectory: Defaults to `DiskCacheStore.defaultRootDirectory`.
    public init(
        namespace: String,
        rootDirectory: URL = DiskCacheStore.defaultRootDirectory,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.directory = rootDirectory.appendingPathComponent(namespace, isDirectory: true)
        self.now = now
    }

    /// `Caches/AppModuleKit`.
    public static var defaultRootDirectory: URL {
        FileManager.default
            .urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("AppModuleKit", isDirectory: true)
    }

    /// Deletes the caches of every module (used by the settings screen).
    public static func removeAllNamespaces(rootDirectory: URL = defaultRootDirectory) {
        try? FileManager.default.removeItem(at: rootDirectory)
    }

    /// Size on disk of every namespace, in bytes.
    public static func totalSize(rootDirectory: URL = defaultRootDirectory) -> Int {
        let files = FileManager.default.enumerator(at: rootDirectory, includingPropertiesForKeys: [.fileSizeKey])
        var total = 0
        while let file = files?.nextObject() as? URL {
            total += (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        }
        return total
    }

    public func value<Value: Codable & Sendable>(forKey key: String, as type: Value.Type) -> Value? {
        let url = fileURL(for: key)
        guard let data = try? Data(contentsOf: url),
              let envelope = try? Self.decoder.decode(CacheEnvelope<Value>.self, from: data)
        else { return nil }
        if envelope.isExpired(now: now()) {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
        return envelope.value
    }

    public func setValue<Value: Codable & Sendable>(_ value: Value, forKey key: String, expiresIn lifetime: TimeInterval?) {
        let envelope = CacheEnvelope(expiresAt: lifetime.map { now().addingTimeInterval($0) }, value: value)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try Self.encoder.encode(envelope).write(to: fileURL(for: key), options: .atomic)
        } catch {
            // A cache must never break the feature that uses it.
        }
    }

    public func removeValue(forKey key: String) {
        try? FileManager.default.removeItem(at: fileURL(for: key))
    }

    public func removeAll() {
        try? FileManager.default.removeItem(at: directory)
    }

    private func fileURL(for key: String) -> URL {
        let safe = key.map { $0.isLetter || $0.isNumber || $0 == "-" ? $0 : "_" }
        return directory.appendingPathComponent(String(safe)).appendingPathExtension("json")
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
