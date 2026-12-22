// swift-tools-version: 6.0
import PackageDescription

/// CartModule: the shared cart that ECommerce fills and checkout empties.
///
/// Depends only on ModuleKit and shared modules, never on another feature module.
/// Sibling packages resolve from the folders next to this one in the monorepo.
let package = Package(
    name: "CartModule",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "CartModule", targets: ["CartModule"]),
    ],
    dependencies: [
        .package(path: "../ModuleKit"),
        .package(path: "../CachingModule"),
        .package(path: "../NavigationModule"),
    ],
    targets: [
        .target(name: "CartModule", dependencies: ["ModuleKit", "CachingModule", "NavigationModule"]),
        .testTarget(name: "CartModuleTests", dependencies: ["CartModule", "ModuleKit", "CachingModule"]),
    ]
)
