// swift-tools-version: 6.0
import PackageDescription

/// LoginModule: sign in, sign up, account screen and the session every other module
/// reads with `resolver.execute(module: "LoginModule", operation: "currentSession")`.
///
/// Depends only on ModuleKit and shared modules, never on another feature module.
/// Sibling packages resolve from the folders next to this one in the monorepo.
let package = Package(
    name: "LoginModule",
    platforms: [.iOS(.v16)],
    products: [
        .library(name: "LoginModule", targets: ["LoginModule"]),
    ],
    dependencies: [
        .package(path: "../ModuleKit"),
        .package(path: "../CachingModule"),
        .package(path: "../NetworkingModule"),
        .package(path: "../NavigationModule"),
    ],
    targets: [
        .target(
            name: "LoginModule",
            dependencies: ["ModuleKit", "CachingModule", "NetworkingModule", "NavigationModule"]
        ),
        .testTarget(name: "LoginModuleTests", dependencies: ["LoginModule", "ModuleKit", "CachingModule"]),
    ]
)
