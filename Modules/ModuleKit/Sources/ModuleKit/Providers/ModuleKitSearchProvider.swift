import Foundation

/// One hit of a global search.
public struct ModuleKitSearchResult: Identifiable, Hashable, Sendable {
    public let id: String
    public let module: ModuleIdentifier
    public let title: String
    public let subtitle: String
    public let systemImage: String
    /// Where to go when the result is selected.
    public let destination: ModuleKitDestination

    public init(id: String, module: ModuleIdentifier, title: String, subtitle: String, systemImage: String, destination: ModuleKitDestination) {
        self.id = id
        self.module = module
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.destination = destination
    }
}

/// Lets a module take part in the app-wide search (products, restaurants, plans...).
///
/// `resolver.search(_:)` queries every provider concurrently and merges the results.
public protocol ModuleKitSearchProvider: ModuleKitProvider {
    func search(_ query: String) async throws -> [ModuleKitSearchResult]
}
