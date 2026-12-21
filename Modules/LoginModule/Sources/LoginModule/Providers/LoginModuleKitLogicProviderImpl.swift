import Foundation
import ModuleKit

/// LoginModule's implementation of `LoginModuleLogicProviders`.
/// Every other module reaches it through `resolver.login` without importing LoginModule.
struct LoginModuleKitLogicProviderImpl: ModuleKitLogicProvider {
    let useCases: LoginUseCases

    func execute(
        for providers: [LoginModuleLogicProviders],
        using additionalData: ModuleKitAdditionalData
    ) async throws -> ModuleKitLogicResult<LoginModuleLogicProviders> {
        typealias Keys = LoginModuleLogicProviders.DataKeys
        var result = ModuleKitLogicResult<LoginModuleLogicProviders>()

        for provider in providers {
            switch provider {
            case .currentSession:
                result[provider] = await useCases.currentSession()

            case .isAuthenticated:
                result[provider] = await useCases.currentSession().isAuthenticated

            case .currentUser:
                guard let user = await useCases.currentSession().user else { throw ModuleKitError.unauthenticated }
                result[provider] = user

            case .accessToken:
                guard let token = await useCases.currentSession().accessToken else { throw ModuleKitError.unauthenticated }
                result[provider] = token

            case .signIn:
                result[provider] = try await useCases.signIn(
                    email: additionalData.value(for: Keys.email),
                    password: additionalData.value(for: Keys.password)
                )

            case .signUp:
                result[provider] = try await useCases.signUp(
                    fullName: additionalData.value(for: Keys.fullName),
                    email: additionalData.value(for: Keys.email),
                    phoneNumber: additionalData.optionalValue(for: Keys.phoneNumber) ?? "",
                    password: additionalData.value(for: Keys.password)
                )

            case .signOut:
                await useCases.signOut()
                result[provider] = true
            }
        }
        return result
    }
}
