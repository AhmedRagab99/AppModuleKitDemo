import ModuleKit
import NavigationModule
import SwiftUI

@MainActor
final class SignInViewModel: ObservableObject {
    @Published var email = ""
    @Published var password = ""
    @Published private(set) var isWorking = false
    @Published var errorMessage: String?

    private let useCases: LoginUseCases

    init(useCases: LoginUseCases) {
        self.useCases = useCases
    }

    var canSubmit: Bool {
        email.contains("@") && password.count >= 6 && !isWorking
    }

    func fillDemoAccount() {
        email = LoginModule.demoCredentials.email
        password = LoginModule.demoCredentials.password
    }

    func signIn() async -> LoginSessionModel? {
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }
        do {
            return try await useCases.signIn(email: email, password: password)
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
}

/// Screen 1: sign in. Used inside the account tab, as a pushed screen and as the sign-in journey.
struct SignInView: View {
    @EnvironmentObject private var router: Router
    @StateObject private var model: SignInViewModel

    private let dependencies: LoginDependencies
    private let reason: String?
    private let onAuthenticated: (@MainActor (LoginSessionModel) -> Void)?
    private let onCancel: (@MainActor () -> Void)?

    init(
        dependencies: LoginDependencies,
        reason: String? = nil,
        onAuthenticated: (@MainActor (LoginSessionModel) -> Void)? = nil,
        onCancel: (@MainActor () -> Void)? = nil
    ) {
        self.dependencies = dependencies
        self.reason = reason
        self.onAuthenticated = onAuthenticated
        self.onCancel = onCancel
        _model = StateObject(wrappedValue: SignInViewModel(useCases: dependencies.useCases))
    }

    var body: some View {
        Form {
            Section {
                LoginHeader(title: "Welcome back", message: reason ?? "Sign in once and every module knows who you are.")
            }

            Section("Account") {
                TextField("Email", text: $model.email)
                    .emailFieldStyle()
                    .textContentType(.username)
                SecureField("Password", text: $model.password)
                    .textContentType(.password)
            }

            if let error = model.errorMessage {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                }
            }

            Section {
                Button {
                    Task { await signIn() }
                } label: {
                    HStack {
                        Spacer()
                        if model.isWorking { ProgressView() } else { Text("Sign in").bold() }
                        Spacer()
                    }
                }
                .disabled(!model.canSubmit)

                Button("Use the demo account") { model.fillDemoAccount() }
            } footer: {
                Text("Demo: \(LoginModule.demoCredentials.email) / \(LoginModule.demoCredentials.password)")
            }

            Section {
                Button("Create an account") { router.push(LoginRoute.signUp) }
                Button("Forgot password?") { router.push(LoginRoute.forgotPassword) }
            }
        }
        .formStyle(.grouped)
        .moduleNavigationTitle("Sign in")
        .navigationDestination(for: LoginRoute.self) { route in
            switch route {
            case .signUp:
                SignUpView(dependencies: dependencies, onAuthenticated: finish)
            case .forgotPassword:
                ForgotPasswordView(dependencies: dependencies)
            }
        }
        .toolbar {
            if let onCancel {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
            }
        }
        .task { dependencies.resolver.trackScreen("Login.SignIn") }
    }

    private func signIn() async {
        guard let session = await model.signIn() else { return }
        finish(session)
    }

    private func finish(_ session: LoginSessionModel) {
        router.popToRoot()
        if let onAuthenticated {
            onAuthenticated(session)
        }
    }
}
