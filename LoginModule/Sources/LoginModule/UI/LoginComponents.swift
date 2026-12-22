import SwiftUI

/// Internal navigation of LoginModule (other modules use `LoginModulePresentations`).
enum LoginRoute: Hashable {
    case signUp
    case forgotPassword
}

/// Field configuration. Keyboard types and most content types are iOS-only (or macOS 14+),
/// so they are applied per platform here instead of in every screen.
extension View {
    func emailFieldStyle() -> some View {
        #if os(iOS)
        self.keyboardType(.emailAddress)
            .textContentType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        #else
        self.autocorrectionDisabled()
        #endif
    }

    func phoneFieldStyle() -> some View {
        #if os(iOS)
        self.keyboardType(.phonePad).textContentType(.telephoneNumber)
        #else
        self
        #endif
    }

    func nameFieldStyle() -> some View {
        #if os(iOS)
        self.textContentType(.name)
        #else
        self
        #endif
    }

    func newPasswordFieldStyle() -> some View {
        #if os(iOS)
        self.textContentType(.newPassword)
        #else
        self
        #endif
    }
}

/// Circle with the user's initials.
struct InitialsAvatar: View {
    let initials: String
    var size: CGFloat = 64

    var body: some View {
        Text(initials)
            .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Circle().fill(LinearGradient(colors: [.indigo, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)))
    }
}

/// Header shown above the auth forms.
struct LoginHeader: View {
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "person.badge.key.fill")
                .font(.system(size: 40))
                .foregroundStyle(.indigo)
            Text(title).font(.title2.bold())
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}
