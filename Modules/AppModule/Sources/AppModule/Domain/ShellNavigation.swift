import ModuleKit
import NavigationModule
import SwiftUI

/// A place in the shell: a tab on iOS, a sidebar row on macOS.
enum ShellSection: Hashable, Identifiable {
    case home
    case module(ModuleIdentifier)
    case search
    case activity
    case catalog
    case settings

    var id: String {
        switch self {
        case .home: "home"
        case .module(let id): "module.\(id.rawValue)"
        case .search: "search"
        case .activity: "activity"
        case .catalog: "catalog"
        case .settings: "settings"
        }
    }
}

/// Navigation state of the shell. It owns one router per section, so a deep link can be
/// routed to the tab that owns the screen instead of being pushed on the current stack.
@MainActor
final class ShellNavigation: ObservableObject {
    @Published var selection: ShellSection = .home
    @Published var unhandledLink: URL?

    let resolver: any ModuleKitResolver
    private var routers: [ShellSection: Router] = [:]

    init(resolver: any ModuleKitResolver) {
        self.resolver = resolver
    }

    /// Modules shown as tabs (iOS) or main sidebar rows (macOS), in order.
    var tabModules: [ModuleDescriptor] {
        resolver.registeredModules.filter { $0.placement == .tab }.sorted { $0.order < $1.order }
    }

    /// Modules reachable from the home launcher (and the macOS sidebar's "More" group).
    var launcherModules: [ModuleDescriptor] {
        resolver.registeredModules.filter { $0.placement == .launcher }.sorted { $0.order < $1.order }
    }

    var tabs: [ShellSection] {
        [.home] + tabModules.map { .module($0.id) }
    }

    func router(for section: ShellSection) -> Router {
        if let router = routers[section] { return router }
        let router = Router(resolver: resolver)
        routers[section] = router
        return router
    }

    // MARK: Deep links

    /// Resolves `url` through the modules' deep link providers and shows the screen.
    @discardableResult
    func open(_ url: URL) -> Bool {
        guard let destination = resolver.destination(for: url) else {
            unhandledLink = url
            resolver.track("deepLink.unhandled", category: .error, parameters: ["url": url.absoluteString])
            return false
        }
        resolver.track("deepLink.opened", parameters: ["url": url.absoluteString, "module": destination.module.rawValue])
        show(destination)
        return true
    }

    /// Shows a screen of any module in the section that owns it.
    func show(_ destination: ModuleKitDestination) {
        let (section, isRoot) = placement(of: destination)
        selection = section
        let router = router(for: section)
        router.dismissSheet()
        router.popToRoot()
        if !isRoot {
            router.push(destination)
        }
    }

    /// Where a destination lives, and whether it is that section's root screen.
    func placement(of destination: ModuleKitDestination) -> (section: ShellSection, isRoot: Bool) {
        if destination.module == .app {
            return appPlacement(of: destination)
        }
        let owner = destination.module
        let isEntry = destination == .entry(of: owner) || destination == entryDestination(of: owner)
        #if os(macOS)
        let ownsSection = (tabModules + launcherModules).contains { $0.id == owner }
        #else
        let ownsSection = tabModules.contains { $0.id == owner }
        #endif
        return ownsSection ? (.module(owner), isEntry) : (.home, false)
    }

    private func appPlacement(of destination: ModuleKitDestination) -> (section: ShellSection, isRoot: Bool) {
        if destination == ModuleKitDestination(AppModulePresentations.home) || destination == ModuleKitDestination(AppModulePresentations.root) {
            return (.home, true)
        }
        #if os(macOS)
        // macOS has a sidebar row for every shell screen; iOS pushes them on the home stack.
        let sections: [AppModulePresentations: ShellSection] = [
            .search: .search, .activity: .activity, .moduleCatalog: .catalog, .settings: .settings,
        ]
        if let match = sections.first(where: { destination == ModuleKitDestination($0.key) }) {
            return (match.value, true)
        }
        #endif
        return (.home, false)
    }

    private func entryDestination(of module: ModuleIdentifier) -> ModuleKitDestination? {
        (try? resolver.entryPresentationProvider(for: module))?.entryDestination
    }
}

extension ModuleKitPresentationProvider {
    /// The entry screen as a typed destination, comparable with deep link destinations.
    var entryDestination: ModuleKitDestination {
        ModuleKitDestination(entryScreen)
    }
}

// MARK: - Environment

private struct ShellNavigationKey: EnvironmentKey {
    static let defaultValue: ShellNavigation? = nil
}

extension EnvironmentValues {
    /// The shell's navigation, when the screen is hosted by `AppRootView`.
    var shellNavigation: ShellNavigation? {
        get { self[ShellNavigationKey.self] }
        set { self[ShellNavigationKey.self] = newValue }
    }
}
