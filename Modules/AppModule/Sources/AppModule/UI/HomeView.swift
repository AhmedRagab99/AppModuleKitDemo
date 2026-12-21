import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 1 (`AppModulePresentations.home`): greeting, widgets of every module and a launcher.
///
/// Nothing here is hard-wired to a feature module: widgets come from
/// `ModuleKitWidgetProvider`s and launcher tiles from the registered descriptors.
struct HomeView: View {
    @EnvironmentObject private var router: Router
    @Environment(\.shellNavigation) private var shell
    @State private var session: LoginSessionModel?

    let dependencies: AppDependencies
    private var resolver: any ModuleKitResolver { dependencies.resolver }

    private var launcherModules: [ModuleDescriptor] {
        resolver.registeredModules.filter { $0.placement != .hidden }.sorted { $0.order < $1.order }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                GreetingCard(session: session, signIn: signIn)

                Button {
                    show(ModuleKitDestination(AppModulePresentations.search))
                } label: {
                    Label("Search products, restaurants and plans", systemImage: "magnifyingglass")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.12)))
                }
                .buttonStyle(.plain)

                widgets
                launcher
                explore
            }
            .padding()
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .moduleNavigationTitle("Home")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    show(ModuleKitDestination(AppModulePresentations.settings))
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("Settings")
            }
        }
        .task {
            resolver.trackScreen("App.Home")
            await loadSession()
            for await _ in resolver.events(.sessionDidChange) {
                await loadSession()
            }
        }
    }

    // MARK: Sections

    @ViewBuilder
    private var widgets: some View {
        let widgets = resolver.widgets
        if !widgets.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionTitle("For you", detail: "\(widgets.count) widgets from \(Set(widgets.map(\.module.id)).count) modules")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 260), spacing: 12)], spacing: 12) {
                    ForEach(Array(widgets.enumerated()), id: \.offset) { _, widget in
                        widget.provider.makeWidget()
                    }
                }
            }
        }
    }

    private var launcher: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Modules", detail: "Registered by the Application")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 12) {
                ForEach(launcherModules) { module in
                    Button {
                        show(.entry(of: module.id))
                    } label: {
                        LauncherTile(module: module)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var explore: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("Under the hood", detail: "How the modules talk to each other")
            VStack(spacing: 0) {
                ExploreRow(title: "Activity", subtitle: "Analytics and cross-module calls, live", systemImage: "waveform.path.ecg") {
                    show(ModuleKitDestination(AppModulePresentations.activity))
                }
                Divider().padding(.leading, 52)
                ExploreRow(title: "Module catalog", subtitle: "Capabilities, logic APIs and a playground", systemImage: "square.stack.3d.up") {
                    show(ModuleKitDestination(AppModulePresentations.moduleCatalog))
                }
                Divider().padding(.leading, 52)
                ExploreRow(title: "Settings", subtitle: "Feature flags, deep links, caches", systemImage: "gearshape") {
                    show(ModuleKitDestination(AppModulePresentations.settings))
                }
            }
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.secondary.opacity(0.08)))
        }
    }

    // MARK: Actions

    /// Inside the shell, screens open in the section that owns them; elsewhere they are pushed.
    private func show(_ destination: ModuleKitDestination) {
        if let shell {
            shell.show(destination)
        } else {
            router.push(destination)
        }
    }

    private func signIn() {
        Task {
            _ = await router.startJourney(
                LoginModuleJourneys.signIn,
                using: [LoginModuleJourneys.DataKeys.reason: "Sign in to see your cart, orders and mobile line on the home screen."]
            )
        }
    }

    /// Login logic: every module reads the session through the same contract.
    private func loadSession() async {
        session = await resolver.login.currentSession()
    }
}

// MARK: - Components

private struct GreetingCard: View {
    let session: LoginSessionModel?
    let signIn: () -> Void

    private var partOfDay: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: "Good morning"
        case 12..<18: "Good afternoon"
        default: "Good evening"
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            if let user = session?.user {
                Text(user.initials)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(.white.opacity(0.25)))
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(partOfDay), \(user.firstName)").font(.title2.bold())
                    Text(user.deliveryAddress).font(.subheadline).opacity(0.85)
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(partOfDay)").font(.title2.bold())
                    Text("One app, seven modules. Sign in once and every module knows it's you.")
                        .font(.subheadline)
                        .opacity(0.9)
                    if session != nil {
                        Button("Sign in", action: signIn)
                            .buttonStyle(.borderedProminent)
                            .tint(.white.opacity(0.25))
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(LinearGradient(colors: [.indigo, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
    }
}

struct SectionTitle: View {
    let title: String
    let detail: String?

    init(_ title: String, detail: String? = nil) {
        self.title = title
        self.detail = detail
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.title3.bold())
            if let detail {
                Text(detail).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

private struct LauncherTile: View {
    let module: ModuleDescriptor

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: module.systemImage)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(RoundedRectangle(cornerRadius: 14).fill(ModuleTint.color(for: module.id)))
            Text(module.displayName)
                .font(.caption.weight(.medium))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}

private struct ExploreRow: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .frame(width: 28)
                    .foregroundStyle(.indigo)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body.weight(.medium))
                    Text(subtitle).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
            }
            .padding(12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A stable color per module, used by the launcher, catalog and activity feed.
///
/// Keyed by id string: the shell knows modules only by their identifiers.
enum ModuleTint {
    static func color(for module: ModuleIdentifier) -> Color {
        switch module.rawValue {
        case "ECommerceModule": .purple
        case "FoodMarketPlaceModule": .orange
        case "TelecomModule": .teal
        case "CartModule": .green
        case "PaymentModule": .blue
        case "LoginModule": .pink
        case ModuleIdentifier.app.rawValue: .indigo
        default: .gray
        }
    }
}
