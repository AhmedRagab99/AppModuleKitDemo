// swift-tools-version: 6.0
import PackageDescription

/// Shared navigation: a `Router` per navigation stack that can push screens of any
/// module (through ModuleKit destinations) and present journeys as `async` calls.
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
