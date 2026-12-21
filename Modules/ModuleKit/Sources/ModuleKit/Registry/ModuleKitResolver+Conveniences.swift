import Foundation

extension ModuleKitResolver {
    // MARK: Discovery

    public func descriptor(for module: ModuleIdentifier) -> ModuleDescriptor? {
        registeredModules.first { $0.id == module }
    }

    public func isRegistered(_ module: ModuleIdentifier) -> Bool {
        descriptor(for: module) != nil
    }

    /// Provider protocols a module implements, for the module catalog.
    public func capabilities(of module: ModuleIdentifier) -> [String] {
        let kinds: [(String, [ModuleIdentifier])] = [
            ("Logic", providers(of: (any ModuleKitLogicProvider).self).map(\.module.id)),
            ("Presentation", providers(of: (any ModuleKitPresentationProvider).self).map(\.module.id)),
            ("Journeys", providers(of: (any ModuleKitJourneyProvider).self).map(\.module.id)),
            ("Analytics", providers(of: (any ModuleKitAnalyticsProvider).self).map(\.module.id)),
            ("Deep links", providers(of: (any ModuleKitDeepLinkProvider).self).map(\.module.id)),
            ("Feature flags", providers(of: (any ModuleKitFeatureFlagProvider).self).map(\.module.id)),
            ("Lifecycle", providers(of: (any ModuleKitLifecycleProvider).self).map(\.module.id)),
            ("Widgets", providers(of: (any ModuleKitWidgetProvider).self).map(\.module.id)),
            ("Search", providers(of: (any ModuleKitSearchProvider).self).map(\.module.id)),
        ]
        return kinds.filter { $0.1.contains(module) }.map(\.0)
    }

    // MARK: Logic

    /// A client for `Api`: the owner's contract, or the caller's mirror of it.
    public func logic<Api: LogicProviderApis>(_ api: Api.Type) -> ModuleKitLogicClient<Api> {
        ModuleKitLogicClient(resolver: self)
    }

    /// Logic operations a module implements (for the module catalog).
    public func logicCatalog(for module: ModuleIdentifier) -> [ModuleKitLogicApiDescription] {
        logicProviders(for: module).flatMap { $0.apiType.apiCatalog }
    }

    // MARK: Analytics

    public func track(_ name: String, category: ModuleKitAnalyticsEvent.Category = .action, parameters: [String: String] = [:]) {
        record(ModuleKitAnalyticsEvent(name: name, category: category, module: callerModule, parameters: parameters))
    }

    public func trackScreen(_ screen: String, parameters: [String: String] = [:]) {
        track(screen, category: .screenView, parameters: parameters)
    }

    // MARK: Events

    public func broadcast(_ name: ModuleKitEvent.Name, payload: [String: String] = [:]) {
        broadcast(ModuleKitEvent(name: name, source: callerModule, payload: payload))
    }

    public func events(_ names: ModuleKitEvent.Name...) -> AsyncStream<ModuleKitEvent> {
        events(named: Set(names))
    }

    // MARK: Feature flags

    /// Every flag declared by a registered module (`ModuleDescriptor.featureFlags`).
    public var featureFlags: [ModuleKitFeatureFlag] {
        registeredModules.flatMap(\.featureFlags)
    }

    /// First non-`nil` answer of the registered flag providers, else the flag's default.
    public func isEnabled(_ flag: ModuleKitFeatureFlag) -> Bool {
        for registered in providers(of: (any ModuleKitFeatureFlagProvider).self) {
            if let value = registered.provider.isEnabled(flag) { return value }
        }
        return flag.defaultValue
    }

    public var mutableFeatureFlags: (any ModuleKitMutableFeatureFlagProvider)? {
        providers(of: (any ModuleKitMutableFeatureFlagProvider).self).first?.provider
    }

    // MARK: Deep links

    public func destination(for url: URL) -> ModuleKitDestination? {
        for registered in providers(of: (any ModuleKitDeepLinkProvider).self) {
            if let destination = registered.provider.destination(for: url) { return destination }
        }
        return nil
    }

    public var supportedDeepLinks: [(module: ModuleDescriptor, url: URL)] {
        providers(of: (any ModuleKitDeepLinkProvider).self).flatMap { registered in
            registered.provider.supportedDeepLinks.map { (registered.module, $0) }
        }
    }

    // MARK: Widgets & search

    public var widgets: [ModuleKitRegisteredProvider<any ModuleKitWidgetProvider>] {
        providers(of: (any ModuleKitWidgetProvider).self).sorted { $0.provider.widgetOrder < $1.provider.widgetOrder }
    }

    /// Queries every search provider concurrently. Failing providers are skipped.
    public func search(_ query: String) async -> [ModuleKitSearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let searchProviders = providers(of: (any ModuleKitSearchProvider).self).map(\.provider)
        return await withTaskGroup(of: [ModuleKitSearchResult].self) { group in
            for provider in searchProviders {
                group.addTask { (try? await provider.search(trimmed)) ?? [] }
            }
            var results: [ModuleKitSearchResult] = []
            for await batch in group { results += batch }
            return results.sorted { ($0.module.rawValue, $0.title) < ($1.module.rawValue, $1.title) }
        }
    }
}
