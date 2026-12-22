import ModuleKit
import NavigationModule
import SwiftUI

/// A fake module that calls Login the way Cart, ECommerce and the App shell do: by name,
/// through `resolver.execute`. It does not import LoginModule.
enum MockConsumerModule: ModuleKitModule {
    static let id: ModuleIdentifier = "MockConsumer"

    static let descriptor = ModuleDescriptor(
        id: id,
        displayName: "Mock Consumer",
        summary: "Runner mock: calls Login's logic like any other module.",
        systemImage: "puzzlepiece.extension",
        placement: .hidden
    )

    @MainActor
    static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider] {
        [MockConsumerPresentation(resolver: resolver)]
    }
}

enum MockConsumerScreens: String, PresentationProviderApis {
    case playground
    static let moduleIdentifier = MockConsumerModule.id
}

struct MockConsumerPresentation: ModuleKitPresentationProvider {
    let resolver: any ModuleKitResolver

    var entryScreen: MockConsumerScreens { .playground }

    @MainActor
    func makeView(for screen: MockConsumerScreens) -> AnyView {
        AnyView(ConsumerPlaygroundView(resolver: resolver))
    }
}

/// Every call here is attributed to "MockConsumer" in the Events tab.
private struct ConsumerPlaygroundView: View {
    @State private var output = "Tap an action."

    let resolver: any ModuleKitResolver

    var body: some View {
        List {
            Section {
                ForEach(["currentSession", "isAuthenticated", "currentUser", "accessToken", "signOut"], id: \.self) { operation in
                    Button(operation) { Task { await run(operation) } }
                }
            } header: {
                Text("Logic")
            } footer: {
                Text("Sign in from the Account tab first to see a session.")
            }

            Section("Output") {
                Text(output)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
            }
        }
        .moduleNavigationTitle("Mock consumer")
    }

    /// Shows the JSON Login answers with, as any caller receives it.
    private func run(_ operation: String) async {
        do {
            let response = try await resolver.execute(module: "LoginModule", operation: operation)
            output = String(decoding: response.responseModel, as: UTF8.self)
        } catch {
            output = "Error: \(error.localizedDescription)"
        }
    }
}
