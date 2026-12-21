import ModuleKit
import SwiftUI

/// A `NavigationStack` driven by a `Router` that can show screens of any module.
///
/// The router is injected as an environment object, so every screen inside can use
/// `@EnvironmentObject var router: Router`.
public struct RoutedNavigationStack<Root: View>: View {
    @ObservedObject private var router: Router
    private let root: Root

    public init(router: Router, @ViewBuilder root: () -> Root) {
        self.router = router
        self.root = root()
    }

    public var body: some View {
        NavigationStack(path: $router.path) {
            root.navigationDestination(for: ModuleKitDestination.self) { destination in
                destination.makeView(resolver: router.resolver)
            }
        }
        .sheet(item: $router.sheet, onDismiss: { router.sheetDidDismiss() }) { sheet in
            sheet.content
        }
        .environmentObject(router)
    }
}

/// A `RoutedNavigationStack` that owns its router. Use it wherever a new stack starts
/// (a tab, a sheet, a runner window).
public struct ModuleNavigationContainer<Root: View>: View {
    @StateObject private var router: Router
    private let root: Root

    public init(resolver: any ModuleKitResolver, @ViewBuilder root: () -> Root) {
        _router = StateObject(wrappedValue: Router(resolver: resolver))
        self.root = root()
    }

    public var body: some View {
        RoutedNavigationStack(router: router) { root }
    }
}

extension View {
    /// Large titles on iOS, plain titles on macOS.
    public func moduleNavigationTitle(_ title: String) -> some View {
        #if os(iOS)
        navigationTitle(title).navigationBarTitleDisplayMode(.large)
        #else
        navigationTitle(title)
        #endif
    }

    /// Inline titles on iOS (detail screens).
    public func moduleInlineNavigationTitle(_ title: String) -> some View {
        #if os(iOS)
        navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        #else
        navigationTitle(title)
        #endif
    }
}
