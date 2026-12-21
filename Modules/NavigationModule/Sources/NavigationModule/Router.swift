import ModuleKit
import SwiftUI

/// Owns the state of one navigation stack.
///
/// - `push(_:)` takes the module's own route values or a `ModuleKitDestination` (a
///   screen of any module, resolved through the registry).
/// - `startJourney(_:)` presents another module's flow and *awaits* its outcome:
/// ```swift
/// let outcome = await router.startJourney(LoginModuleJourneys.signIn)
/// guard outcome.isCompleted else { return }
/// ```
@MainActor
public final class Router: ObservableObject {
    public struct Sheet: Identifiable {
        public let id = UUID()
        public let content: AnyView
    }

    @Published public var path = NavigationPath()
    @Published public var sheet: Sheet?

    public let resolver: any ModuleKitResolver
    private var pendingJourney: (name: String, continuation: CheckedContinuation<ModuleKitJourneyOutcome, Never>)?
    private var lastDismissal: Date?

    public init(resolver: any ModuleKitResolver) {
        self.resolver = resolver
    }

    // MARK: Stack

    /// Pushes a module-internal route (registered with `.navigationDestination(for:)`).
    public func push<Route: Hashable>(_ route: Route) {
        path.append(route)
    }

    /// Pushes a screen of any module.
    public func push(_ destination: ModuleKitDestination) {
        path.append(destination)
    }

    /// Pushes a typed screen of any module: `router.push(screen: CartModulePresentations.cart)`.
    public func push<Screen: PresentationProviderApis>(screen: Screen) {
        push(ModuleKitDestination(screen))
    }

    public func pop() {
        guard !path.isEmpty else { return }
        path.removeLast()
    }

    public func popToRoot() {
        path = NavigationPath()
    }

    /// Resolves a deep link through the registry and pushes it. Returns `false` when no module handles it.
    @discardableResult
    public func open(_ url: URL) -> Bool {
        guard let destination = resolver.destination(for: url) else { return false }
        push(destination)
        return true
    }

    // MARK: Sheets

    /// Presents a screen of any module modally, in its own navigation stack.
    public func present(_ destination: ModuleKitDestination) {
        let resolver = resolver
        sheet = Sheet(content: AnyView(
            ModuleNavigationContainer(resolver: resolver) {
                destination.makeView(resolver: resolver)
            }
            .modifier(SheetChrome())
        ))
    }

    public func dismissSheet() {
        sheet = nil
    }

    // MARK: Journeys

    /// Presents a journey of any module and suspends until it finishes or is dismissed.
    public func startJourney(_ request: ModuleKitJourneyRequest) async -> ModuleKitJourneyOutcome {
        finishJourney(.cancelled)
        resolver.track("journey.started", category: .journey, parameters: ["journey": request.name])

        let content: AnyView
        do {
            content = try request.makeView(resolver: resolver) { [weak self] outcome in
                self?.finishJourney(outcome)
            }
        } catch {
            resolver.track("journey.unavailable", category: .error, parameters: ["journey": request.name, "error": error.localizedDescription])
            return .failed(error.localizedDescription)
        }

        // A sheet that is still animating away cannot be replaced right away
        // (sign in → pay presents two journeys back to back).
        if let lastDismissal, Date().timeIntervalSince(lastDismissal) < 0.6 {
            try? await Task.sleep(for: .milliseconds(600))
        }

        let resolver = resolver
        return await withCheckedContinuation { continuation in
            pendingJourney = (request.name, continuation)
            sheet = Sheet(content: AnyView(
                ModuleNavigationContainer(resolver: resolver) { content }
                    .modifier(SheetChrome())
            ))
        }
    }

    public func startJourney<Journey: JourneyProviderApis>(
        _ journey: Journey,
        using additionalData: ModuleKitAdditionalData = [:]
    ) async -> ModuleKitJourneyOutcome {
        await startJourney(ModuleKitJourneyRequest(journey, using: additionalData))
    }

    /// Called by the stack when the sheet goes away (also after a swipe-down).
    func sheetDidDismiss() {
        finishJourney(.cancelled)
    }

    private func finishJourney(_ outcome: ModuleKitJourneyOutcome) {
        guard let pending = pendingJourney else { return }
        pendingJourney = nil
        sheet = nil
        lastDismissal = Date()

        let status: String = switch outcome {
        case .completed: "completed"
        case .cancelled: "cancelled"
        case .failed: "failed"
        }
        resolver.track("journey.finished", category: .journey, parameters: ["journey": pending.name, "outcome": status])
        pending.continuation.resume(returning: outcome)
    }
}

/// Sizing for sheets on macOS, where they do not size themselves.
private struct SheetChrome: ViewModifier {
    func body(content: Content) -> some View {
        #if os(macOS)
        content.frame(minWidth: 460, idealWidth: 520, minHeight: 560, idealHeight: 640)
        #else
        content
        #endif
    }
}
