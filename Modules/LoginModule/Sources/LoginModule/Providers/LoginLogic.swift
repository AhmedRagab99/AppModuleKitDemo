import Foundation
import ModuleKit

/// LoginModule's logic. Other modules run it with
/// `resolver.execute(module: "LoginModule", operation: "currentSession")` and decode the
/// response into their own copy of the model. The operations are listed in
/// `Contract/LoginContract.swift`.
struct LoginLogic: ModuleKitLogicContract {
    let useCases: LoginUseCases

    private enum Operation: String {
        case currentSession, isAuthenticated, currentUser, accessToken, signIn, signUp, signOut
    }

    private struct SignInInput: Decodable {
        let email: String
        let password: String
    }

    private struct SignUpInput: Decodable {
        let fullName: String
        let email: String
        let password: String
        let phoneNumber: String?
    }

    func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse {
        guard let known = Operation(rawValue: operation) else {
            throw ModuleKitError.unknownOperation(module: module, operation: operation)
        }
        let context = "\(module).\(operation)"
        let model: any Encodable
        switch known {
        case .currentSession:
            model = await useCases.currentSession()
        case .isAuthenticated:
            model = await useCases.currentSession().isAuthenticated
        case .currentUser:
            guard let user = await useCases.currentSession().user else { throw ModuleKitError.unauthenticated }
            model = user
        case .accessToken:
            guard let token = await useCases.currentSession().accessToken else { throw ModuleKitError.unauthenticated }
            model = token
        case .signIn:
            let input = try ModuleKitJSON.decode(SignInInput.self, from: payload, context: context)
            model = try await useCases.signIn(email: input.email, password: input.password)
        case .signUp:
            let input = try ModuleKitJSON.decode(SignUpInput.self, from: payload, context: context)
            model = try await useCases.signUp(fullName: input.fullName, email: input.email, phoneNumber: input.phoneNumber ?? "", password: input.password)
        case .signOut:
            await useCases.signOut()
            model = true
        }
        return try ModuleKitLogicResponse(module: module, model: model)
    }
}
