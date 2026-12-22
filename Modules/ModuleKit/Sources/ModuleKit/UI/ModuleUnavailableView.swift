import SwiftUI

/// Shown when a screen belongs to a module the current host did not register, or the
/// module cannot draw it.
public struct ModuleUnavailableView: View {
    private let module: ModuleIdentifier
    private let message: String

    public init(module: ModuleIdentifier, error: Error) {
        self.module = module
        self.message = error.localizedDescription
    }

    public init(module: ModuleIdentifier, message: String) {
        self.module = module
        self.message = message
    }

    public var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "puzzlepiece.extension")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text("\(module.rawValue) unavailable")
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
