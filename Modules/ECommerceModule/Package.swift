// swift-tools-version: 6.0
import PackageDescription

/// ECommerceModule: catalog, product details, search and wishlist.
///
/// Depends only on ModuleKit and shared modules, never on another feature module.
/// `Runner/` holds a standalone app that runs this module with mock providers.
let package = Package(
    name: "ECommerceModule",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "ECommerceModule", targets: ["ECommerceModule"]),
    ],
    dependencies: [
        .package(path: "../ModuleKit"),
        .package(path: "../CachingModule"),
        .package(path: "../NetworkingModule"),
        .package(path: "../NavigationModule"),
    ],
    targets: [
        .target(
            name: "ECommerceModule",
            dependencies: ["ModuleKit", "CachingModule", "NetworkingModule", "NavigationModule"]
        ),
        .testTarget(name: "ECommerceModuleTests", dependencies: ["ECommerceModule", "ModuleKit", "CachingModule"]),
    ]
)
