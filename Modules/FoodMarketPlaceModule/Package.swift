// swift-tools-version: 6.0
import PackageDescription

/// FoodMarketPlaceModule: restaurants, menus, dishes and live order tracking.
///
/// Depends only on ModuleKit and shared modules, never on another feature module.
let package = Package(
    name: "FoodMarketPlaceModule",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "FoodMarketPlaceModule", targets: ["FoodMarketPlaceModule"]),
    ],
    dependencies: [
        .package(path: "../ModuleKit"),
        .package(path: "../CachingModule"),
        .package(path: "../NetworkingModule"),
        .package(path: "../NavigationModule"),
    ],
    targets: [
        .target(
            name: "FoodMarketPlaceModule",
            dependencies: ["ModuleKit", "CachingModule", "NetworkingModule", "NavigationModule"]
        ),
        .testTarget(name: "FoodMarketPlaceModuleTests", dependencies: ["FoodMarketPlaceModule", "ModuleKit", "CachingModule"]),
    ]
)
