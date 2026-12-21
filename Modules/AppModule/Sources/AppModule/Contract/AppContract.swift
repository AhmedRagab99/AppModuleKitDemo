import Foundation
import ModuleKit

// AppModule's public contract. AppModule is the shell that composes every other module's
// UI; the Application shows `AppModulePresentations.root`. Feature modules do not call the
// shell, so no module keeps a mirror of this contract today.

extension ModuleIdentifier {
    public static let app: ModuleIdentifier = "AppModule"
}

public enum AppModuleLogicProviders: String, LogicProviderApis {
    case appInfo
    /// Latest analytics events captured by the shell's activity feed, newest first.
    case recentActivity

    public static let moduleIdentifier: ModuleIdentifier = .app

    public var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .appInfo: AppInfoModel.self
        case .recentActivity: [ModuleKitAnalyticsEvent].self
        }
    }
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
        public typealias Logic = AppModuleLogicProviders
        public typealias Screens = AppModulePresentations
    }
}
