import SwiftUI

/// Multi-step user flows a module offers to others (sign in, checkout, top-up...).
///
/// A journey is presented modally by the caller and finishes with an outcome, so a
/// module can say "make sure the user is signed in, then continue" without knowing
/// which screens that takes. Like screens, journeys are `Codable` so a caller's copy of
/// the enum is converted to the owner's.
public protocol JourneyProviderApis: Codable, Hashable, Sendable {
    static var moduleIdentifier: ModuleIdentifier { get }
}

/// How a journey ended.
public enum ModuleKitJourneyOutcome: Sendable {
    /// Finished successfully with the journey's output (a session, a receipt...).
    case completed(any ModuleKitModel)
    case cancelled
    case failed(String)

    public var isCompleted: Bool {
        if case .completed = self { return true }
        return false
    }

    /// The output as `T`: the owner's model, or the caller's copy of it (converted through `Codable`).
    public func output<T: ModuleKitModel>(as type: T.Type = T.self) -> T? {
        guard case .completed(let output) = self else { return nil }
        if let typed = output as? T { return typed }
        return try? ModuleKitCodableBridge.convert(output, to: T.self, context: "journey output")
    }
}

/// Builds the flows of one `JourneyProviderApis` contract.
public protocol ModuleKitJourneyProvider<Journey>: ModuleKitProvider {
    associatedtype Journey: JourneyProviderApis

    /// Returns the first screen of `journey`. The flow calls `completion` exactly once.
    @MainActor
    func makeJourney(
        _ journey: Journey,
        using additionalData: ModuleKitAdditionalData,
        completion: @escaping @MainActor (ModuleKitJourneyOutcome) -> Void
    ) -> AnyView
}

extension ModuleKitJourneyProvider {
    public var journeyType: any JourneyProviderApis.Type { Journey.self }

    /// `true` when `journey` (the provider's own type or a copy of it) is one of its flows.
    public func accepts(_ journey: some JourneyProviderApis) -> Bool {
        ModuleKitCodableBridge.canConvert(journey, to: Journey.self)
    }

    /// Starts `journey` when it is one of this provider's flows, given either as the
    /// provider's own type or as another module's copy of it. `nil` otherwise.
    @MainActor
    public func makeJourney(
        converting journey: some JourneyProviderApis,
        using additionalData: ModuleKitAdditionalData,
        completion: @escaping @MainActor (ModuleKitJourneyOutcome) -> Void
    ) -> AnyView? {
        guard let own = try? ModuleKitCodableBridge.convert(journey, to: Journey.self, context: "") else { return nil }
        return makeJourney(own, using: additionalData, completion: completion)
    }
}

// MARK: - Type-erased request

/// A journey of *any* module, ready to be presented by a router.
public struct ModuleKitJourneyRequest: Identifiable, @unchecked Sendable {
    public let id = UUID()
    public let module: ModuleIdentifier
    public let name: String

    private let build: @MainActor (any ModuleKitResolver, @escaping @MainActor (ModuleKitJourneyOutcome) -> Void) throws -> AnyView

    public init<Journey: JourneyProviderApis>(_ journey: Journey, using additionalData: ModuleKitAdditionalData = [:]) {
        self.module = Journey.moduleIdentifier
        self.name = "\(Journey.moduleIdentifier.rawValue).\(String(describing: journey))"
        self.build = { resolver, completion in
            try resolver.makeJourney(journey, using: additionalData, completion: completion)
        }
    }

    @MainActor
    public func makeView(
        resolver: any ModuleKitResolver,
        completion: @escaping @MainActor (ModuleKitJourneyOutcome) -> Void
    ) throws -> AnyView {
        try build(resolver, completion)
    }
}
