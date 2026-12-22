import Foundation
import ModuleKit

// The app's name and build as Cart reads them from AppModule's `appInfo` logic
// (`resolver.execute(module: "AppModule", operation: "appInfo")`), with only the fields the
// cart screen shows. Cart does not import AppModule.

struct AppInfoModel: ModuleKitModel, Hashable {
    let appName: String
    let version: String
    let build: String
}
