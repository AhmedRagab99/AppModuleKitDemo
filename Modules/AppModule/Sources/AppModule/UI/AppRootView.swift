import ModuleKit
import NavigationModule
import SwiftUI

/// The container (`AppModulePresentations.root`): the whole shell, hosting the five screens.
///
/// iOS shows a tab bar (Home plus every `.tab` module); macOS shows a sidebar that also
/// lists launcher modules and the shell's own screens. Tabs come from the registry, so a
/// new module appears here as soon as the Application registers it.
struct AppRootView: View {
    @StateObject private var navigation: ShellNavigation
    @State private var cartCount = 0
    @Environment(\.scenePhase) private var scenePhase

    let dependencies: AppDependencies
    private var resolver: any ModuleKitResolver { dependencies.resolver }

    init(dependencies: AppDependencies) {
        self.dependencies = dependencies
        _navigation = StateObject(wrappedValue: ShellNavigation(resolver: dependencies.resolver))
    }

    var body: some View {
        shell
            .environment(\.shellNavigation, navigation)
            // Any module can open another module's screen with `openURL(appmodulekit://...)`.
            .environment(\.openURL, OpenURLAction { url in
                guard url.scheme == ModuleKitDeepLink.scheme else { return .systemAction }
                navigation.open(url)
                return .handled
            })
            .onOpenURL { url in navigation.open(url) }
            .onChange(of: scenePhase) { phase in
                switch phase {
                case .active: resolver.broadcast(.appDidBecomeActive)
                case .background: resolver.broadcast(.appDidEnterBackground)
                default: break
                }
            }
            .alert(
                "Link not supported",
                isPresented: Binding(get: { navigation.unhandledLink != nil }, set: { if !$0 { navigation.unhandledLink = nil } }),
                presenting: navigation.unhandledLink
            ) { _ in
                Button("OK", role: .cancel) {}
            } message: { url in
                Text("No registered module handles \(url.absoluteString).")
            }
            .task {
                resolver.trackScreen("App.Root")
                // `-openURL appmodulekit://…` in the scheme's launch arguments starts the app on
                // any module's screen (handy for development, UI tests and screenshots).
                if let link = UserDefaults.standard.string(forKey: "openURL"), let url = URL(string: link) {
                    navigation.open(url)
                }
                await refreshCartCount()
                // Cart logic, called through its contract: the shell never imports CartModule.
                for await _ in resolver.events(.cartDidChange, .sessionDidChange) {
                    await refreshCartCount()
                }
            }
    }

    // MARK: Layout

    #if os(macOS)
    private var shell: some View {
        NavigationSplitView {
            List(selection: Binding(get: { Optional(navigation.selection) }, set: { if let section = $0 { navigation.selection = section } })) {
                Section {
                    sidebarRow(.home)
                    ForEach(navigation.tabModules) { module in sidebarRow(.module(module.id)) }
                }
                if !navigation.launcherModules.isEmpty {
                    Section("More") {
                        ForEach(navigation.launcherModules) { module in sidebarRow(.module(module.id)) }
                    }
                }
                Section("App") {
                    sidebarRow(.search)
                    sidebarRow(.activity)
                    sidebarRow(.catalog)
                    sidebarRow(.settings)
                }
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 220)
        } detail: {
            stack(for: navigation.selection)
                .id(navigation.selection)
        }
    }

    private func sidebarRow(_ section: ShellSection) -> some View {
        Label(title(of: section), systemImage: systemImage(of: section))
            .badge(section == .module(.cart) ? cartCount : 0)
            .tag(section)
    }
    #else
    private var shell: some View {
        TabView(selection: $navigation.selection) {
            ForEach(navigation.tabs) { section in
                stack(for: section)
                    .tabItem { Label(title(of: section), systemImage: systemImage(of: section)) }
                    .badge(section == .module(.cart) ? cartCount : 0)
                    .tag(section)
            }
        }
    }
    #endif

    private func stack(for section: ShellSection) -> some View {
        RoutedNavigationStack(router: navigation.router(for: section)) {
            root(of: section)
        }
    }

    @ViewBuilder
    private func root(of section: ShellSection) -> some View {
        switch section {
        case .home: HomeView(dependencies: dependencies)
        case .module(let id): ModuleKitDestination.entry(of: id).makeView(resolver: resolver)
        case .search: GlobalSearchView(dependencies: dependencies)
        case .activity: ActivityView(dependencies: dependencies)
        case .catalog: ModuleCatalogView(dependencies: dependencies)
        case .settings: SettingsView(dependencies: dependencies)
        }
    }

    private func title(of section: ShellSection) -> String {
        switch section {
        case .home: "Home"
        case .module(let id): resolver.descriptor(for: id)?.displayName ?? id.rawValue
        case .search: "Search"
        case .activity: "Activity"
        case .catalog: "Modules"
        case .settings: "Settings"
        }
    }

    private func systemImage(of section: ShellSection) -> String {
        switch section {
        case .home: "house"
        case .module(let id): resolver.descriptor(for: id)?.systemImage ?? "square.dashed"
        case .search: "magnifyingglass"
        case .activity: "waveform.path.ecg"
        case .catalog: "square.stack.3d.up"
        case .settings: "gearshape"
        }
    }

    private func refreshCartCount() async {
        let cart = resolver.logic(CartModuleLogicProviders.self)
        guard cart.isAvailable else { return }
        cartCount = (try? await cart.execute(.itemCount, as: Int.self)) ?? 0
    }
}
