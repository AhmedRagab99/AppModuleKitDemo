import SwiftUI

/// A card a module contributes to the home dashboard of the AppModule shell.
///
/// The home screen is composed from every registered widget provider, so a module can
/// appear on it (balance, cart total, live order...) without the shell importing it.
public protocol ModuleKitWidgetProvider: ModuleKitProvider {
    /// Lower values are shown first.
    var widgetOrder: Int { get }

    @MainActor
    func makeWidget() -> AnyView
}
