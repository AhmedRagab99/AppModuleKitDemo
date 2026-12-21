// swift-tools-version: 6.0
import PackageDescription

/// CartModule: the shared cart that ECommerce and FoodMarketPlace fill and Payment pays.
///
/// Depends only on ModuleKit and shared modules, never on another feature module.
/// Sibling packages resolve from the superproject's `Modules/` folder.
let package = Package(
    name: "CartModule",
    platforms: [.iOS(.v16), .macOS(.v13)],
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
