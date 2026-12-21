import CachingModule
import Foundation
import ModuleKit
import NavigationModule
import SwiftUI
import Testing
@testable import AppModule

// MARK: - Test doubles

/// A fake tab module with two screens and deep links, to test the shell's routing.
private enum ShopScreens: String, PresentationProviderApis {
    case catalog
    case detail

    static let moduleIdentifier: ModuleIdentifier = "TestShop"
}

private struct ShopPresentation: ModuleKitPresentationProvider, ModuleKitDeepLinkProvider {
    var entryScreen: ShopScreens { .catalog }

    @MainActor
    func makeView(for screen: ShopScreens) -> AnyView { AnyView(Text(screen.rawValue)) }

    var supportedDeepLinks: [URL] { [ModuleKitDeepLink.url("shop"), ModuleKitDeepLink.url("shop", "detail")] }

    func destination(for url: URL) -> ModuleKitDestination? {
        guard url.host == "shop" else { return nil }
        return ModuleKitDeepLink.pathSegments(of: url).first == "detail"
            ? ModuleKitDestination(ShopScreens.detail)
            : ModuleKitDestination(ShopScreens.catalog)
    }
}

/// A flag owned by the test module, declared in its descriptor like a real module's.
private extension ModuleKitFeatureFlag {
    static let shopInsights = ModuleKitFeatureFlag(key: "shop.insights", title: "Insights", summary: "", owner: "TestShop", defaultValue: false)
}

private let shopDescriptor = ModuleDescriptor(
    id: "TestShop", displayName: "Shop", summary: "Test tab", systemImage: "bag", placement: .tab, order: 1,
    featureFlags: [.shopInsights]
)

@MainActor
private func makeRegistry() async throws -> (ModuleRegistry, PreferencesStore) {
    let defaults = UserDefaults(suiteName: "AppModuleTests.\(UUID().uuidString)")!
    let preferences = PreferencesStore(namespace: "flags", defaults: defaults)
    let registry = ModuleRegistry()
    try await registry.registerModule(
        AppModule.descriptor,
        for: AppModule.makeProviders(resolver: registry.resolver(for: .app), preferences: preferences)
    )
    try await registry.registerModule(shopDescriptor, for: [ShopPresentation()])
    return (registry, preferences)
}

private func firstEvent(_ stream: AsyncStream<ModuleKitEvent>) async -> ModuleKitEvent? {
    for await event in stream { return event }
    return nil
}

// MARK: - Tests

@Suite("AppModule")
@MainActor
struct AppModuleTests {
    @Test("appInfo lists every registered module")
    func appInfo() async throws {
        let (registry, _) = try await makeRegistry()
        let info = try await registry.resolver(for: .application)
            .logic(AppModuleLogicProviders.self)
            .execute(.appInfo, as: AppInfoModel.self)
        #expect(info.registeredModules == ["AppModule", "TestShop"])
    }

    @Test("The activity feed receives analytics events of every module")
    func activityFeed() async throws {
        let (registry, _) = try await makeRegistry()
        registry.resolver(for: "TestShop").track("shop.opened")

        let app = registry.resolver(for: .application).logic(AppModuleLogicProviders.self)
        var events: [ModuleKitAnalyticsEvent] = []
        for _ in 0..<50 where !events.contains(where: { $0.name == "shop.opened" }) {
            try await Task.sleep(for: .milliseconds(10))
            events = try await app.execute(.recentActivity, as: [ModuleKitAnalyticsEvent].self)
        }
        let event = try #require(events.first { $0.name == "shop.opened" })
        #expect(event.module == "TestShop")
    }

    @Test("Feature flag overrides win over defaults and are broadcast")
    func featureFlags() async throws {
        let (registry, _) = try await makeRegistry()
        let resolver = registry.resolver(for: .application)
        let changes = resolver.events(.featureFlagsDidChange)

        #expect(resolver.featureFlags == [.shopInsights])
        #expect(resolver.isEnabled(.shopInsights) == false)
        let flags = try #require(resolver.mutableFeatureFlags)
        flags.setEnabled(true, for: .shopInsights)
        #expect(resolver.isEnabled(.shopInsights))

        let change = await firstEvent(changes)
        #expect(change?.payload["flag"] == "shop.insights")
        #expect(change?.source == .app)

        flags.reset()
        #expect(resolver.isEnabled(.shopInsights) == false)
    }

    @Test("Shell deep links resolve to AppModule screens")
    func shellDeepLinks() async throws {
        let (registry, _) = try await makeRegistry()
        let resolver = registry.resolver(for: .application)
        #expect(resolver.destination(for: ModuleKitDeepLink.url("app", "settings")) == ModuleKitDestination(AppModulePresentations.settings))
        #expect(resolver.destination(for: ModuleKitDeepLink.url("app", "modules")) == ModuleKitDestination(AppModulePresentations.moduleCatalog))
        #expect(resolver.supportedDeepLinks.filter { $0.module.id == .app }.count == 4)
    }

    @Test("Deep links open in the tab of the module that owns the screen")
    func deepLinkRouting() async throws {
        let (registry, _) = try await makeRegistry()
        let shell = ShellNavigation(resolver: registry.resolver(for: .app))
        let shopRouter = shell.router(for: .module("TestShop"))

        #expect(shell.tabs == [.home, .module("TestShop")])

        // The entry screen selects the tab without pushing anything.
        #expect(shell.open(ModuleKitDeepLink.url("shop")))
        #expect(shell.selection == .module("TestShop"))
        #expect(shopRouter.path.isEmpty)

        // Any other screen is pushed on that tab's stack.
        shell.selection = .home
        #expect(shell.open(ModuleKitDeepLink.url("shop", "detail")))
        #expect(shell.selection == .module("TestShop"))
        #expect(shopRouter.path.count == 1)

        // Links nobody handles are reported, not swallowed.
        #expect(shell.open(ModuleKitDeepLink.url("nowhere")) == false)
        #expect(shell.unhandledLink == ModuleKitDeepLink.url("nowhere"))
    }
}
