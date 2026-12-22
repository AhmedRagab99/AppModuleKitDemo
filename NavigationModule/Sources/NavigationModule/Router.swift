import ModuleKit
import SwiftUI

/// Owns the state of one navigation stack.
///
/// `push(_:)` takes the module's own route values or a `ModuleKitDestination` (a screen
/// from a deep link, widget or search result, resolved through the registry). A module
/// pushes only its own screens: it reaches other modules through their logic.
@MainActor
public final class Router: ObservableObject {
    public struct Sheet: Identifiable {
        public let id = UUID()
        public let content: AnyView
    }

    @Published public var path = NavigationPath()
    @Published public var sheet: Sheet?

    public let resolver: any ModuleKitResolver

    public init(resolver: any ModuleKitResolver) {
        self.resolver = resolver
    }

    // MARK: Stack

    /// Pushes a module-internal route (registered with `.navigationDestination(for:)`).
    public func push<Route: Hashable>(_ route: Route) {
        path.append(route)
    }

    /// Pushes a screen of any module.
    public func push(_ destination: ModuleKitDestination) {
        path.append(destination)
    }

    /// Pushes one of the module's own screens: `router.push(screen: CartModulePresentations.checkoutReview)`.
    public func push<Screen: PresentationProviderApis>(screen: Screen) {
        push(ModuleKitDestination(screen))
    }

    public func pop() {
        guard !path.isEmpty else { return }
        path.removeLast()
    }

    public func popToRoot() {
        path = NavigationPath()
    }

    /// Resolves a deep link through the registry and pushes it. Returns `false` when no module handles it.
    @discardableResult
    public func open(_ url: URL) -> Bool {
        guard let destination = resolver.destination(for: url) else { return false }
        push(destination)
        return true
    }

    // MARK: Sheets

    /// Presents a screen modally, in its own navigation stack.
    public func present(_ destination: ModuleKitDestination) {
        let resolver = resolver
        sheet = Sheet(content: AnyView(
            ModuleNavigationContainer(resolver: resolver) {
                destination.makeView(resolver: resolver)
            }
            .modifier(SheetChrome())
        ))
    }

    public func dismissSheet() {
        sheet = nil
    }
}

/// Sizing for sheets on macOS, where they do not size themselves.
private struct SheetChrome: ViewModifier {
    func body(content: Content) -> some View {
        #if os(macOS)
        content.frame(minWidth: 460, idealWidth: 520, minHeight: 560, idealHeight: 640)
        #else
        content
        #endif
    }
}
