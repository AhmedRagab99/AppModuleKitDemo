import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 5 (`AppModulePresentations.moduleCatalog`): every registered module and what it
/// offers. Expanding a module shows its capabilities, deep links and a playground that runs
/// its parameterless logic APIs.
struct ModuleCatalogView: View {
    @EnvironmentObject private var router: Router
    @State private var expanded: Set<ModuleIdentifier> = []
    @State private var outputs: [String: String] = [:]
    @State private var running: String?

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
        ForEach(resolver.logicCatalog(for: module.id)) { api in
            logicRow(api, module: module.id)
        }
        ForEach(resolver.supportedDeepLinks.filter { $0.module.id == module.id }.map { $0.url }, id: \.self) { url in
            Label(url.absoluteString, systemImage: "link")
                .font(.caption.monospaced())
                .textSelection(.enabled)
        }
    }

    private func logicRow(_ api: ModuleKitLogicApiDescription, module: ModuleIdentifier) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(api.name).font(.body.monospaced().weight(.semibold))
                    Text("→ \(api.outputType)").font(.caption.monospaced()).foregroundStyle(.secondary)
                }
                Spacer()
                if api.canRunWithoutInput {
                    Button {
                        Task { await run(api, module: module) }
                    } label: {
                        if running == api.id {
                            ProgressView()
                        } else {
                            Label("Run", systemImage: "play.fill")
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(running != nil)
                } else {
                    Text("needs \(api.requiredKeys.joined(separator: ", "))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                }
            }
            if let output = outputs[api.id] {
                ScrollView(.horizontal) {
                    Text(output)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .padding(8)
                }
                .frame(maxHeight: 220)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.1)))
            }
        }
        .padding(.vertical, 2)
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

    /// Calls the module's real implementation through the registry, as other modules do.
    private func run(_ api: ModuleKitLogicApiDescription, module: ModuleIdentifier) async {
        running = api.id
        defer { running = nil }
        do {
            let output = try await resolver.executeLogic(module: module, api: api.name)
            outputs[api.id] = ModuleKitJSON.prettyString(output)
        } catch {
            outputs[api.id] = "Error: \(error.localizedDescription)"
        }
    }
}
