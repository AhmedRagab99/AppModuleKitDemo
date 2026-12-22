import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 5 (`AppModulePresentations.moduleCatalog`): every registered module and what it
/// offers. Expanding a module shows its capabilities and deep links.
struct ModuleCatalogView: View {
    @EnvironmentObject private var router: Router
    @State private var expanded: Set<ModuleIdentifier> = []

    let dependencies: AppDependencies
    private var resolver: any ModuleKitResolver { dependencies.resolver }

    private var featureModules: [ModuleDescriptor] {
        resolver.registeredModules.filter { $0.placement != .hidden }.sorted { $0.order < $1.order }
    }

    private var otherModules: [ModuleDescriptor] {
        resolver.registeredModules.filter { $0.placement == .hidden }
    }

    var body: some View {
        List {
            Section {
                Text("Modules depend only on ModuleKit and the shared modules. Everything below was discovered at runtime from what each module registered.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Section("Feature modules") {
                ForEach(featureModules) { module in moduleRow(module) }
            }
            if !otherModules.isEmpty {
                Section("Shell and host") {
                    ForEach(otherModules) { module in moduleRow(module) }
                }
            }
        }
        .moduleNavigationTitle("Modules")
        .task { resolver.trackScreen("App.ModuleCatalog") }
    }

    // MARK: Rows

    private func moduleRow(_ module: ModuleDescriptor) -> some View {
        DisclosureGroup(isExpanded: isExpanded(module.id)) {
            details(of: module)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: module.systemImage)
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 8).fill(ModuleTint.color(for: module.id)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(module.displayName).font(.body.weight(.medium))
                    Text(resolver.capabilities(of: module.id).joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
    }

    @ViewBuilder
    private func details(of module: ModuleDescriptor) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(module.summary)
            Text("\(module.id.rawValue) \(module.version) · \(module.placement.rawValue)")
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
        }
        if (try? resolver.entryPresentationProvider(for: module.id)) != nil {
            Button("Open \(module.displayName)") {
                router.push(ModuleKitDestination.entry(of: module.id))
            }
        }
        ForEach(resolver.supportedDeepLinks.filter { $0.module.id == module.id }.map { $0.url }, id: \.self) { url in
            Label(url.absoluteString, systemImage: "link")
                .font(.caption.monospaced())
                .textSelection(.enabled)
        }
    }

    // MARK: Actions

    private func isExpanded(_ module: ModuleIdentifier) -> Binding<Bool> {
        Binding(
            get: { expanded.contains(module) },
            set: { isExpanded in
                if isExpanded { expanded.insert(module) } else { expanded.remove(module) }
            }
        )
    }
}
