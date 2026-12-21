// swift-tools-version: 6.0
import PackageDescription

/// PaymentModule: the payment page, payment methods, receipts and the checkout journey.
///
/// Depends only on ModuleKit and shared modules, never on another feature module:
/// it adds add-ons to the cart and clears it through its own mirror of Cart's contract
/// (`Sources/PaymentModule/Consumed/CartContract.swift`).
let package = Package(
    name: "PaymentModule",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "PaymentModule", targets: ["PaymentModule"]),
    ],
    dependencies: [
        .package(path: "../ModuleKit"),
        .package(path: "../CachingModule"),
        .package(path: "../NetworkingModule"),
        .package(path: "../NavigationModule"),
    ],
    targets: [
        .target(
            name: "PaymentModule",
            dependencies: ["ModuleKit", "CachingModule", "NetworkingModule", "NavigationModule"]
        ),
        .testTarget(name: "PaymentModuleTests", dependencies: ["PaymentModule", "ModuleKit", "CachingModule"]),
    ]
)
