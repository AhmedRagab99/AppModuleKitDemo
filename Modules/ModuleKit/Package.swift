// swift-tools-version: 6.0
import PackageDescription

/// ModuleKit holds the interfaces of the AppModuleKit super-app: the provider protocols,
/// the registry and the routing between modules. It knows no feature module.
///
/// It has **no dependencies**. Every other package depends on it:
/// - each feature module declares its own contract and implements the provider protocols for it,
/// - a module that uses another declares a mirror of the parts it needs, and calls it through
///   the resolver; calls are routed by module id and API name and models cross as JSON,
/// - callers (the Application, SPM runners) register implementations in a `ModuleRegistry`.
let package = Package(
    name: "ModuleKit",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "ModuleKit", targets: ["ModuleKit"]),
    ],
    targets: [
        .target(name: "ModuleKit"),
        .testTarget(name: "ModuleKitTests", dependencies: ["ModuleKit"]),
    ]
)
