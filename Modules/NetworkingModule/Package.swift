// swift-tools-version: 6.0
import PackageDescription

/// Shared HTTP layer: endpoints, an API client with interceptors, a URLSession transport
/// and an in-process stub server used by the demo modules.
/// A leaf package with no dependencies, usable by any module.
let package = Package(
    name: "NetworkingModule",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "NetworkingModule", targets: ["NetworkingModule"]),
    ],
    targets: [
        .target(name: "NetworkingModule"),
        .testTarget(name: "NetworkingModuleTests", dependencies: ["NetworkingModule"]),
    ]
)
