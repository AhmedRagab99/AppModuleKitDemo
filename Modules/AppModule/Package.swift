// swift-tools-version: 6.0
import PackageDescription

/// AppModule: the super-app shell. Tabs, home dashboard, global search, activity feed,
/// settings and the module catalog, all built from what other modules registered.
///
/// Depends only on ModuleKit and shared modules, never on another feature module.
let package = Package(
    name: "AppModule",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "AppModule", targets: ["AppModule"]),
    ],
    dependencies: [
        .package(path: "../ModuleKit"),
        .package(path: "../CachingModule"),
        .package(path: "../NavigationModule"),
    ],
    targets: [
        .target(name: "AppModule", dependencies: ["ModuleKit", "CachingModule", "NavigationModule"]),
        .testTarget(name: "AppModuleTests", dependencies: ["AppModule", "ModuleKit", "CachingModule", "NavigationModule"]),
    ]
)
