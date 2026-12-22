// swift-tools-version: 6.0
import PackageDescription

/// Shared navigation: a `Router` per navigation stack that pushes a module's own screens and
/// the ModuleKit destinations that deep links, widgets and search results carry.
let package = Package(
    name: "NavigationModule",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "NavigationModule", targets: ["NavigationModule"]),
    ],
    dependencies: [
        .package(path: "../ModuleKit"),
    ],
    targets: [
        .target(name: "NavigationModule", dependencies: ["ModuleKit"]),
    ]
)
