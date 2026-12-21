import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 2 (`AppModulePresentations.search`): one search box over every module.
///
/// `resolver.search(_:)` asks every registered `ModuleKitSearchProvider` in parallel
/// (ECommerce products, Food restaurants and dishes, Telecom plans...).
struct GlobalSearchView: View {
    @EnvironmentObject private var router: Router
    @State private var query = ""
    @State private var results: [ModuleKitSearchResult] = []
    @State private var isSearching = false

    let dependencies: AppDependencies
    private var resolver: any ModuleKitResolver { dependencies.resolver }

    private static let suggestions = ["Headphones", "Pizza", "Unlimited", "Sushi", "Watch"]

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var groups: [(module: ModuleIdentifier, title: String, results: [ModuleKitSearchResult])] {
        Dictionary(grouping: results, by: \.module)
            .map { module, results in (module, resolver.descriptor(for: module)?.displayName ?? module.rawValue, results) }
            .sorted { $0.title < $1.title }
    }

    var body: some View {
        List {
            if trimmedQuery.isEmpty {
                Section {
                    ForEach(Self.suggestions, id: \.self) { suggestion in
                        Button {
                            query = suggestion
                        } label: {
                            Label(suggestion, systemImage: "magnifyingglass")
                        }
                    }
                } header: {
                    Text("Try")
                } footer: {
                    Text("\(searchModuleCount) modules answer searches through ModuleKitSearchProvider. The shell never imports them.")
                }
            } else if results.isEmpty && !isSearching {
                Text("No results for “\(trimmedQuery)”").foregroundStyle(.secondary)
            } else {
                ForEach(groups, id: \.module) { group in
                    Section(group.title) {
                        ForEach(group.results) { result in
                            Button {
                                router.push(result.destination)
                            } label: {
                                SearchResultRow(result: result)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .overlay {
            if isSearching && results.isEmpty {
                ProgressView()
            }
        }
        .searchable(text: $query, prompt: "Products, restaurants, plans…")
        .moduleNavigationTitle("Search")
        .task { resolver.trackScreen("App.Search") }
        .task(id: trimmedQuery) {
            // Debounce typing, then fan out to every search provider.
            guard !trimmedQuery.isEmpty else {
                results = []
                return
            }
            isSearching = true
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            let found = await resolver.search(trimmedQuery)
            guard !Task.isCancelled else { return }
            results = found
            isSearching = false
            resolver.track("search.performed", parameters: ["query": trimmedQuery, "results": String(found.count)])
        }
    }

    private var searchModuleCount: Int {
        Set(resolver.providers(of: (any ModuleKitSearchProvider).self).map(\.module.id)).count
    }
}

private struct SearchResultRow: View {
    let result: ModuleKitSearchResult

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: result.systemImage)
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(RoundedRectangle(cornerRadius: 8).fill(ModuleTint.color(for: result.module)))
            VStack(alignment: .leading, spacing: 2) {
                Text(result.title).font(.body.weight(.medium))
                Text(result.subtitle).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}
