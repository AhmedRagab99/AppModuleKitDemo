import Foundation

/// An analytics event. The registry stamps `module` with the caller, so modules only
/// describe *what* happened.
public struct ModuleKitAnalyticsEvent: ModuleKitModel, Hashable, Identifiable {
    public enum Category: String, ModuleKitModel, Hashable, CaseIterable {
        case screenView
        case action
        /// A cross-module logic call recorded automatically by `ModuleKitLogicClient`.
        case logic
        case journey
        case lifecycle
        case error
    }

    public let id: UUID
    public let name: String
    public let category: Category
    /// The module that produced the event.
    public let module: ModuleIdentifier
    public let parameters: [String: String]
    public let timestamp: Date

    public init(
        id: UUID = UUID(),
        name: String,
        category: Category,
        module: ModuleIdentifier,
        parameters: [String: String] = [:],
        timestamp: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.module = module
        self.parameters = parameters
        self.timestamp = timestamp
    }
}

/// A destination for analytics events (Firebase, a console logger, an in-app activity feed...).
///
/// Several can be registered; the registry fans every event out to all of them.
public protocol ModuleKitAnalyticsProvider: ModuleKitProvider {
    func log(_ event: ModuleKitAnalyticsEvent)
}
