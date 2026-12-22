import Foundation

/// Lets a module own a slice of the app's URL space (`appmodulekit://cart`, ...).
///
/// The host passes every incoming URL to the registry, which asks each deep link
/// provider in turn. The first destination returned wins.
public protocol ModuleKitDeepLinkProvider: ModuleKitProvider {
    /// Example links, listed by the deep link playground in AppModule.
    var supportedDeepLinks: [URL] { get }

    /// The screen to show for `url`, or `nil` when the module does not handle it.
    func destination(for url: URL) -> ModuleKitDestination?
}

public enum ModuleKitDeepLink {
    /// URL scheme registered by the Application (`appmodulekit://`).
    public static let scheme = "appmodulekit"

    /// Builds `appmodulekit://<host>/<path...>`.
    public static func url(_ host: String, _ path: String...) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.path = path.isEmpty ? "" : "/" + path.joined(separator: "/")
        return components.url!
    }

    /// Non-empty path segments of `url` (`/product/42` → `["product", "42"]`).
    public static func pathSegments(of url: URL) -> [String] {
        url.path.split(separator: "/").map(String.init)
    }
}
