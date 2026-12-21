import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 4 (entry screen): the signed-in account, or the sign-in form when signed out.
struct AccountView: View {
    @State private var session: LoginSessionModel?
    @State private var isSigningOut = false

    let dependencies: LoginDependencies

    var body: some View {
        Group {
            if let session, session.isAuthenticated, let user = session.user {
                profile(user: user, session: session)
            } else if session != nil {
                SignInView(dependencies: dependencies, onAuthenticated: { self.session = $0 })
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task {
            await reload()
            // Sign-ins started from other modules (journeys) update this screen too.
            for await _ in dependencies.resolver.events(.sessionDidChange) {
                await reload()
            }
        }
    }

    private func profile(user: LoginUserModel, session: LoginSessionModel) -> some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    InitialsAvatar(initials: user.initials)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(user.fullName).font(.title3.bold())
                        Text(user.email).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)
            }

            Section("Details") {
                LabeledContent("Phone", value: user.phoneNumber)
                LabeledContent("Delivery address", value: user.deliveryAddress)
                LabeledContent("Member since", value: user.memberSince.formatted(date: .abbreviated, time: .omitted))
            }

            Section {
                LabeledContent("Access token", value: String(session.accessToken?.prefix(14) ?? "") + "…")
                if let expiresAt = session.expiresAt {
                    LabeledContent("Expires", value: expiresAt.formatted(date: .abbreviated, time: .shortened))
                }
            } header: {
                Text("Session")
            } footer: {
                Text("Cart, Payment, ECommerce, FoodMarketPlace, Telecom and the App shell read this session through LoginModuleLogicProviders. None of them imports LoginModule.")
            }

            Section {
                Button(role: .destructive) {
                    Task {
                        isSigningOut = true
                        await dependencies.useCases.signOut()
                        isSigningOut = false
                        await reload()
                    }
                } label: {
                    HStack {
                        Text("Sign out")
                        if isSigningOut {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .moduleNavigationTitle("Account")
        .task { dependencies.resolver.trackScreen("Login.Account") }
    }

    private func reload() async {
        session = await dependencies.useCases.currentSession()
    }
}
