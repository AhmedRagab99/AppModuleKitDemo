import ModuleKit
import os

/// The default analytics provider of the Application (registered by `AppModuleBootstrap`
/// as a host provider): every event goes to the unified log, visible in Xcode's console.
///
/// A real app would register a Firebase/Amplitude provider here the same way.
public struct ConsoleAnalyticsProvider: ModuleKitAnalyticsProvider {
    private let logger = Logger(subsystem: "dev.appmodulekit.app", category: "analytics")

    public init() {}

    public func log(_ event: ModuleKitAnalyticsEvent) {
        let parameters = event.parameters
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: " ")
        // Parameters can hold user identifiers, so they stay private in the log.
        logger.info("[\(event.module.rawValue, privacy: .public)] \(event.category.rawValue, privacy: .public) \(event.name, privacy: .public) \(parameters, privacy: .private)")
    }
}
