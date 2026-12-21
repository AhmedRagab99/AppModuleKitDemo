import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 3: search the catalog.
struct ProductSearchView: View {
    @EnvironmentObject private var router: Router
    @State private var query = ""
    @State private var results: [ECommerceProductModel] = []
    @State private var isSearching = false

    let dependencies: ECommerceDependencies

    var body: some View {
        List {
            if query.isEmpty {
                Text("Search by name, brand or category, for example \"audio\" or \"Thread\".")
                    .foregroundStyle(.secondary)
            } else if results.isEmpty && !isSearching {
                Text("No products match \"\(query)\".").foregroundStyle(.secondary)
            }
            ForEach(results) { product in
                Button {
                    router.push(ECommerceRoute.product(id: product.id))
                } label: {
                    ProductRow(product: product)
                }
                .buttonStyle(.plain)
            }
        }
        .overlay { if isSearching { ProgressView() } }
        .searchable(text: $query, prompt: "Products, brands, categories")
        .moduleInlineNavigationTitle("Search")
        .navigationDestination(for: ECommerceRoute.self) { route in
            if case .product(let id) = route {
                ProductDetailView(dependencies: dependencies, productID: id)
            }
        }
        .task(id: query) {
            // Debounce: the task restarts on every keystroke.
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            isSearching = true
            results = (try? await dependencies.catalog.search(query)) ?? []
            isSearching = false
            if !query.isEmpty {
                dependencies.resolver.track("ecommerce.search", parameters: ["query": query, "results": String(results.count)])
            }
        }
    }
}
