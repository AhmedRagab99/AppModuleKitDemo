// swift-tools-version: 6.0
import PackageDescription

/// ModuleKit holds the interfaces of the AppModuleKit super-app: the provider protocols,
/// the registry and the routing between modules. It knows no feature module.
///
/// It has **no dependencies**. Every other package depends on it:
/// - each feature module implements `ModuleKitLogicContract` once and the provider protocols it needs,
/// - a module calls another with `resolver.execute(module:operation:payload:)`: calls are routed
///   by module name, payloads and responses cross as JSON, and the caller decodes the response
///   into its own model,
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
