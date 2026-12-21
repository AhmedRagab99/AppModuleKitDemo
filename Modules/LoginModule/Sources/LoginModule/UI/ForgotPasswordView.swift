import ModuleKit
import SwiftUI

/// Screen 3: request a password reset link.
struct ForgotPasswordView: View {
    @State private var email = ""
    @State private var isWorking = false
    @State private var message: String?
    @State private var isError = false

    let dependencies: LoginDependencies

    var body: some View {
        Form {
            Section {
                LoginHeader(title: "Reset your password", message: "We'll email you a link to choose a new password.")
            }
            Section("Email") {
                TextField("you@example.com", text: $email)
                    .emailFieldStyle()
            }
            if let message {
                Section {
                    Label(message, systemImage: isError ? "exclamationmark.triangle.fill" : "paperplane.fill")
                        .foregroundStyle(isError ? .red : .green)
                }
            }
            Section {
                Button {
                    Task { await send() }
                } label: {
                    HStack {
                        Spacer()
                        if isWorking { ProgressView() } else { Text("Send reset link").bold() }
                        Spacer()
                    }
                }
                .disabled(email.isEmpty || isWorking)
            }
        }
        .formStyle(.grouped)
        .moduleInlineNavigationTitle("Forgot password")
        .task { dependencies.resolver.trackScreen("Login.ForgotPassword") }
    }

    private func send() async {
        isWorking = true
        defer { isWorking = false }
        do {
            message = try await dependencies.useCases.requestPasswordReset(email: email)
            isError = false
        } catch {
            message = error.localizedDescription
            isError = true
        }
    }
}
