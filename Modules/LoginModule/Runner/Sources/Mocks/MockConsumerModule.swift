import ModuleKit
import NavigationModule
import SwiftUI

/// A fake module that consumes Login the way Cart, Payment, ECommerce, Food, Telecom and
/// the App shell do: through its own mirror of Login's contract (ConsumedLoginContract.swift).
enum MockConsumerModule: ModuleKitModule {
    static let id: ModuleIdentifier = "MockConsumer"

    static let descriptor = ModuleDescriptor(
        id: id,
        displayName: "Mock Consumer",
        summary: "Runner mock: calls Login's logic and journey like any other module.",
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
    @EnvironmentObject private var router: Router
    @State private var output = "Tap an action."

    let resolver: any ModuleKitResolver

    var body: some View {
        List {
            Section {
                Button("Start the sign-in journey") {
                    Task {
                        let outcome = await router.startJourney(
                            LoginModuleJourneys.signIn,
                            using: [LoginModuleJourneys.DataKeys.reason: "The mock consumer needs you to sign in."]
                        )
                        switch outcome {
                        case .completed(let session): show(session)
                        case .cancelled: output = "Journey cancelled."
                        case .failed(let message): output = "Journey failed: \(message)"
                        }
                    }
                }
            } header: {
                Text("Journey")
            } footer: {
                Text("Payment and Cart start this journey before checkout.")
            }

            Section("Logic") {
                ForEach([LoginModuleLogicProviders.currentSession, .isAuthenticated, .currentUser, .accessToken, .signOut], id: \.self) { api in
                    Button(api.rawValue) { Task { await run(api) } }
                }
            }

            Section("Output") {
                Text(output)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
            }
        }
        .moduleNavigationTitle("Mock consumer")
    }

    private func run(_ api: LoginModuleLogicProviders) async {
        do {
            let result = try await resolver.logic(LoginModuleLogicProviders.self).execute(for: [api])
            if let value = result[api] { show(value) }
        } catch {
            output = "Error: \(error.localizedDescription)"
        }
    }

    private func show(_ value: any ModuleKitModel) {
        output = ModuleKitJSON.prettyString(value)
    }
}
