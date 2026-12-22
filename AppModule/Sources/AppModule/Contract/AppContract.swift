import Foundation
import ModuleKit

// AppModule's public contract. AppModule is the shell that composes every other module's
// UI; the Application shows `AppModulePresentations.root`. CartModule runs `appInfo` to
// show the app's name and build on the cart screen.
//
// Logic, through `resolver.execute(module: "AppModule", operation:)`:
//   appInfo        → AppInfoModel
//   recentActivity → [ModuleKitAnalyticsEvent] (the shell's activity feed, newest first)

extension ModuleIdentifier {
    public static let app: ModuleIdentifier = "AppModule"
}

public struct AppInfoModel: ModuleKitModel, Hashable {
    public let appName: String
    public let version: String
    public let build: String
    public let registeredModules: [String]

    public init(appName: String, version: String, build: String, registeredModules: [String]) {
        self.appName = appName
        self.version = version
        self.build = build
        self.registeredModules = registeredModules
    }
}

public enum AppModulePresentations: String, PresentationProviderApis {
    /// The whole shell: tab bar on iOS, sidebar on macOS.
    case root
    case home
    case search
    case activity
    case settings
    case moduleCatalog

    public static let moduleIdentifier: ModuleIdentifier = .app
}

extension ModuleProvidersNameSpace {
    public enum App {
        public typealias Screens = AppModulePresentations
    }
}
