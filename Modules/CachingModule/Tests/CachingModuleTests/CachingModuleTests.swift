import Foundation
import Testing
@testable import CachingModule

private struct Profile: Codable, Sendable, Equatable {
    let name: String
}

/// A clock the tests can move forward.
private final class TestClock: @unchecked Sendable {
    var current = Date(timeIntervalSince1970: 1_000)
    func advance(_ seconds: TimeInterval) { current = current.addingTimeInterval(seconds) }
}

@Suite("CachingModule")
struct CachingModuleTests {
    @Test("Memory cache stores values and honours expiry")
    func memoryExpiry() async {
        let clock = TestClock()
        let cache = InMemoryCacheStore(now: { clock.current })
        await cache.setValue(Profile(name: "Ada"), forKey: "profile", expiresIn: 60)
        #expect(await cache.value(forKey: "profile", as: Profile.self) == Profile(name: "Ada"))

        clock.advance(61)
        #expect(await cache.value(forKey: "profile", as: Profile.self) == nil)
    }

    @Test("Disk cache round-trips values and isolates namespaces")
    func diskRoundTrip() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }

        let cart = DiskCacheStore(namespace: "Cart", rootDirectory: root)
        let login = DiskCacheStore(namespace: "Login", rootDirectory: root)
        await cart.setValue([1, 2, 3], forKey: "items")
        await login.setValue(Profile(name: "Grace"), forKey: "session")

        #expect(await cart.value(forKey: "items", as: [Int].self) == [1, 2, 3])
        await cart.removeAll()
        #expect(await cart.value(forKey: "items", as: [Int].self) == nil)
        #expect(await login.value(forKey: "session", as: Profile.self) == Profile(name: "Grace"))
    }

    @Test("Disk cache entries expire")
    func diskExpiry() async {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let clock = TestClock()
        let cache = DiskCacheStore(namespace: "Food", rootDirectory: root, now: { clock.current })

        await cache.setValue("menu", forKey: "menu/1", expiresIn: 10)
        #expect(await cache.value(forKey: "menu/1", as: String.self) == "menu")
        clock.advance(11)
        #expect(await cache.value(forKey: "menu/1", as: String.self) == nil)
    }

    @Test("value(forKey:orLoad:) loads once")
    func loadThrough() async throws {
        let cache = InMemoryCacheStore()
        let first = try await cache.value(forKey: "answer") { 42 }
        let second = try await cache.value(forKey: "answer") { 0 }
        #expect(first == 42)
        #expect(second == 42)
    }

    @Test("Preferences are namespaced")
    func preferences() throws {
        let suite = "CachingModuleTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let flags = PreferencesStore(namespace: "Flags", defaults: defaults)
        let other = PreferencesStore(namespace: "Other", defaults: defaults)
        flags.set(true, forKey: "applePay")
        other.set("keep", forKey: "value")

        #expect(flags.value(forKey: "applePay", as: Bool.self) == true)
        flags.removeAll()
        #expect(flags.value(forKey: "applePay", as: Bool.self) == nil)
        #expect(other.value(forKey: "value", as: String.self) == "keep")
    }
}
