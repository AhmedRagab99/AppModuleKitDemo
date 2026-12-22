import CachingModule
import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 4 (`AppModulePresentations.settings`): account, feature flags, deep links, storage.
struct SettingsView: View {
    @EnvironmentObject private var router: Router
    @Environment(\.openURL) private var openURL
    @State private var session: LoginSessionModel?
    @State private var flagValues: [String: Bool] = [:]
    @State private var cacheSize = 0
    @State private var appInfo: AppInfoModel?
    @State private var isWorking = false

    let dependencies: AppDependencies
    private var resolver: any ModuleKitResolver { dependencies.resolver }

    /// Flags declared by the registered modules, grouped by the module that owns them.
    private var flagGroups: [(owner: ModuleIdentifier, flags: [ModuleKitFeatureFlag])] {
        Dictionary(grouping: resolver.featureFlags, by: \.owner)
            .map { (owner: $0.key, flags: $0.value) }
            .sorted { $0.owner < $1.owner }
    }

    private var deepLinkGroups: [(module: ModuleDescriptor, urls: [URL])] {
        Dictionary(grouping: resolver.supportedDeepLinks, by: { $0.module.id })
            .compactMap { _, links in links.first.map { (module: $0.module, urls: links.map { $0.url }) } }
            .sorted { $0.module.order < $1.module.order }
    }

    var body: some View {
        Form {
            account
            featureFlags
            deepLinks
            storage
            about
        }
        .formStyle(.grouped)
        .moduleNavigationTitle("Settings")
        .task {
            resolver.trackScreen("App.Settings")
            reloadFlags()
            cacheSize = DiskCacheStore.totalSize()
            appInfo = try? await resolver.execute(module: ModuleIdentifier.app.rawValue, operation: "appInfo").decode(AppInfoModel.self)
            await loadSession()
        }
    }

    // MARK: Sections

    private var account: some View {
        Section {
            if let user = session?.user {
                LabeledContent(user.fullName, value: user.email)
                Button("Sign out", role: .destructive) {
                    Task { await signOut() }
                }
                .disabled(isWorking)
            } else {
                Text("Signed out").foregroundStyle(.secondary)
                Button("Sign in") {
                    router.push(ModuleKitDestination.entry(of: "LoginModule"))
                }
            }
        } header: {
            Text("Account")
        } footer: {
            Text("Signing out runs LoginModule's signOut operation through resolver.execute. Other screens read the session again when they appear.")
        }
    }

    private var featureFlags: some View {
        Section {
            ForEach(flagGroups, id: \.owner) { group in
                ForEach(group.flags) { flag in
                    Toggle(isOn: binding(for: flag)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(flag.title)
                            Text("\(resolver.descriptor(for: flag.owner)?.displayName ?? flag.owner.rawValue) · \(flag.summary)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .toggleStyle(.switch)
                    .disabled(resolver.mutableFeatureFlags == nil)
                }
            }
            Button("Reset to defaults") {
                resolver.mutableFeatureFlags?.reset()
                reloadFlags()
            }
        } header: {
            Text("Feature flags")
        } footer: {
            Text("AppModule registered a ModuleKitMutableFeatureFlagProvider. Modules read flags with resolver.isEnabled(_:) and never see who stores them.")
        }
    }

    private var deepLinks: some View {
        Section {
            ForEach(deepLinkGroups, id: \.module.id) { group in
                DisclosureGroup(group.module.displayName) {
                    ForEach(group.urls, id: \.self) { url in
                        Button {
                            openURL(url)
                        } label: {
                            Text(url.absoluteString)
                                .font(.caption.monospaced())
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
        } header: {
            Text("Deep links")
        } footer: {
            Text("Each module declares its links with ModuleKitDeepLinkProvider. Opening one here takes the same path as opening it from Safari.")
        }
    }

    private var storage: some View {
        Section {
            LabeledContent("Cached data", value: Int64(cacheSize).formatted(.byteCount(style: .file)))
            Button("Clear cached data", role: .destructive) {
                DiskCacheStore.removeAllNamespaces()
                cacheSize = DiskCacheStore.totalSize()
            }
        } header: {
            Text("Storage")
        } footer: {
            Text("Modules cache with CachingModule (shared). Data a module keeps in memory is read again after a relaunch.")
        }
    }

    private var about: some View {
        Section("About") {
            if let appInfo {
                LabeledContent("Version", value: "\(appInfo.version) (\(appInfo.build))")
                LabeledContent("Registered modules", value: "\(appInfo.registeredModules.count)")
            }
            Button("Module catalog") {
                router.push(screen: AppModulePresentations.moduleCatalog)
            }
        }
    }

    // MARK: Flags

    private func binding(for flag: ModuleKitFeatureFlag) -> Binding<Bool> {
        Binding(
            get: { flagValues[flag.key] ?? flag.defaultValue },
            set: { isEnabled in
                resolver.mutableFeatureFlags?.setEnabled(isEnabled, for: flag)
                resolver.track("featureFlag.changed", parameters: ["flag": flag.key, "isEnabled": String(isEnabled)])
                reloadFlags()
            }
        )
    }

    private func reloadFlags() {
        flagValues = Dictionary(resolver.featureFlags.map { ($0.key, resolver.isEnabled($0)) }) { first, _ in first }
    }

    // MARK: Login

    private func loadSession() async {
        session = (try? await resolver.execute(module: "LoginModule", operation: "currentSession").decode(LoginSessionModel.self)) ?? .signedOut
    }

    private func signOut() async {
        isWorking = true
        _ = try? await resolver.execute(module: "LoginModule", operation: "signOut")
        isWorking = false
        await loadSession()
    }
}
