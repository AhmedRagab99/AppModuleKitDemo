import Foundation
import ModuleKit
import SwiftUI

/// Screens and deep links of LoginModule.
struct LoginModulePresentationProvider: ModuleKitPresentationProvider, ModuleKitDeepLinkProvider {
    let dependencies: LoginDependencies

    var entryScreen: LoginModulePresentations { .account }

    @MainActor
    func makeView(for screen: LoginModulePresentations) -> AnyView {
        switch screen {
        case .account: AnyView(AccountView(dependencies: dependencies))
        case .signIn: AnyView(SignInView(dependencies: dependencies))
        case .signUp: AnyView(SignUpView(dependencies: dependencies))
        case .forgotPassword: AnyView(ForgotPasswordView(dependencies: dependencies))
        }
    }

    var supportedDeepLinks: [URL] {
        [ModuleKitDeepLink.url("login", "account"), ModuleKitDeepLink.url("login", "sign-in")]
    }

    func destination(for url: URL) -> ModuleKitDestination? {
        guard url.scheme == ModuleKitDeepLink.scheme, url.host == "login" else { return nil }
        switch ModuleKitDeepLink.pathSegments(of: url).first {
        case "sign-in": return ModuleKitDestination(LoginModulePresentations.signIn)
        case "sign-up": return ModuleKitDestination(LoginModulePresentations.signUp)
        default: return ModuleKitDestination(LoginModulePresentations.account)
        }
    }
}

/// The sign-in journey any module can start with `router.startJourney(LoginModuleJourneys.signIn)`.
struct LoginModuleJourneyProvider: ModuleKitJourneyProvider {
    let dependencies: LoginDependencies

    @MainActor
    func makeJourney(
        _ journey: LoginModuleJourneys,
        using additionalData: ModuleKitAdditionalData,
        completion: @escaping @MainActor (ModuleKitJourneyOutcome) -> Void
    ) -> AnyView {
        switch journey {
        case .signIn:
            AnyView(SignInView(
                dependencies: dependencies,
                reason: additionalData.optionalValue(for: LoginModuleJourneys.DataKeys.reason),
                onAuthenticated: { completion(.completed($0)) },
                onCancel: { completion(.cancelled) }
            ))
        }
    }
}
