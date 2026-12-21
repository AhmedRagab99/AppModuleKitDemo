// swift-tools-version: 6.0
import PackageDescription

/// TelecomModule: line dashboard, plans, top-ups and usage insights.
///
/// Depends only on ModuleKit and shared modules, never on another feature module:
/// it charges plans and top-ups through PaymentModule's contract.
let package = Package(
    name: "TelecomModule",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "TelecomModule", targets: ["TelecomModule"]),
    ],
    dependencies: [
        .package(path: "../ModuleKit"),
        .package(path: "../CachingModule"),
        .package(path: "../NetworkingModule"),
        .package(path: "../NavigationModule"),
    ],
    targets: [
        .target(
            name: "TelecomModule",
            dependencies: ["ModuleKit", "CachingModule", "NetworkingModule", "NavigationModule"]
        ),
        .testTarget(name: "TelecomModuleTests", dependencies: ["TelecomModule", "ModuleKit", "CachingModule"]),
    ]
)
