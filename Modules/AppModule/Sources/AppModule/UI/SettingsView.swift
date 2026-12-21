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
            appInfo = try? await resolver.logic(AppModuleLogicProviders.self).execute(.appInfo, as: AppInfoModel.self)
            await loadSession()
            for await _ in resolver.events(.sessionDidChange) {
                await loadSession()
            }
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
                    Task { _ = await router.startJourney(LoginModuleJourneys.signIn) }
                }
            }
        } header: {
            Text("Account")
        } footer: {
            Text("Signing out goes through LoginModuleLogicProviders.signOut. Every module hears login.sessionDidChange and refreshes.")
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
                // Modules drop their in-memory state through their lifecycle providers.
                resolver.broadcast(.cachesDidClear)
            }
        } header: {
            Text("Storage")
        } footer: {
            Text("Modules cache with CachingModule (shared). Clearing broadcasts app.cachesDidClear.")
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
        session = await resolver.login.currentSession()
    }

    private func signOut() async {
        isWorking = true
        _ = try? await resolver.login.execute(.signOut, as: Bool.self)
        isWorking = false
        await loadSession()
    }
}
