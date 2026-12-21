// swift-tools-version: 6.0
import PackageDescription

/// Shared persistence helpers: in-memory, on-disk and preference stores.
/// A leaf package with no dependencies, usable by any module.
let package = Package(
    name: "CachingModule",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "CachingModule", targets: ["CachingModule"]),
    ],
    targets: [
        .target(name: "CachingModule"),
        .testTarget(name: "CachingModuleTests", dependencies: ["CachingModule"]),
    ]
)
