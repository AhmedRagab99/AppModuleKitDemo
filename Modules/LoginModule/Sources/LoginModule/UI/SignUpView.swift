import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 2: create an account.
struct SignUpView: View {
    @EnvironmentObject private var router: Router
    @State private var fullName = ""
    @State private var email = ""
    @State private var phoneNumber = ""
    @State private var password = ""
    @State private var isWorking = false
    @State private var errorMessage: String?

    let dependencies: LoginDependencies
    var onAuthenticated: (@MainActor (LoginSessionModel) -> Void)?

    private var canSubmit: Bool {
        fullName.count >= 2 && email.contains("@") && password.count >= 8 && !isWorking
    }

    var body: some View {
        Form {
            Section {
                LoginHeader(title: "Create your account", message: "One account for shopping, food, telecom and payments.")
            }
            Section("Profile") {
                TextField("Full name", text: $fullName)
                    .nameFieldStyle()
                TextField("Email", text: $email)
                    .emailFieldStyle()
                TextField("Phone number (optional)", text: $phoneNumber)
                    .phoneFieldStyle()
            }
            Section {
                SecureField("Password", text: $password)
                    .newPasswordFieldStyle()
            } footer: {
                Text("At least 8 characters.")
            }
            if let errorMessage {
                Section {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                }
            }
            Section {
                Button {
                    Task { await signUp() }
                } label: {
                    HStack {
                        Spacer()
                        if isWorking { ProgressView() } else { Text("Create account").bold() }
                        Spacer()
                    }
                }
                .disabled(!canSubmit)
            }
        }
        .formStyle(.grouped)
        .moduleInlineNavigationTitle("Sign up")
        .task { dependencies.resolver.trackScreen("Login.SignUp") }
    }

    private func signUp() async {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        do {
            let session = try await dependencies.useCases.signUp(fullName: fullName, email: email, phoneNumber: phoneNumber, password: password)
            if let onAuthenticated {
                onAuthenticated(session)
            } else {
                router.popToRoot()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
