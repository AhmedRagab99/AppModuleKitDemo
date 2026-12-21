import CachingModule
import Foundation
import ModuleKit
import NetworkingModule

/// Holds the session and talks to the auth API.
actor LoginService {
    private static let sessionKey = "session"

    private let client: APIClient
    private let cache: any CacheStore
    private var session: LoginSessionModel?

    init(client: APIClient, cache: any CacheStore) {
        self.client = client
        self.cache = cache
    }

    /// The session, restored from the cache on first use. Expired sessions count as signed out.
    func currentSession() async -> LoginSessionModel {
        if session == nil {
            let stored = await cache.value(forKey: Self.sessionKey, as: LoginSessionModel.self) ?? .signedOut
            // A sign-in or sign-out may have finished while this call waited for the cache.
            if session == nil { session = stored }
        }
        guard let session, session.isAuthenticated else { return .signedOut }
        return session
    }

    func signIn(email: String, password: String) async throws -> LoginSessionModel {
        let session = try await client.send(LoginAPI.signIn(email: email, password: password))
        await store(session)
        return session
    }

    func signUp(fullName: String, email: String, phoneNumber: String, password: String) async throws -> LoginSessionModel {
        let session = try await client.send(LoginAPI.signUp(fullName: fullName, email: email, phoneNumber: phoneNumber, password: password))
        await store(session)
        return session
    }

    func requestPasswordReset(email: String) async throws -> String {
        try await client.send(LoginAPI.resetPassword(email: email)).message
    }

    func signOut() async {
        session = .signedOut
        await cache.removeValue(forKey: Self.sessionKey)
    }

    private func store(_ session: LoginSessionModel) async {
        self.session = session
        await cache.setValue(session, forKey: Self.sessionKey)
    }
}

/// The module's use cases: called by its own screens *and* by its logic provider, so a
/// sign-in started from any module is tracked and broadcast the same way.
struct LoginUseCases: Sendable {
    let service: LoginService
    let resolver: any ModuleKitResolver

    func currentSession() async -> LoginSessionModel {
        await service.currentSession()
    }

    func signIn(email: String, password: String) async throws -> LoginSessionModel {
        let session = try await service.signIn(email: email.trimmingCharacters(in: .whitespaces), password: password)
        didChange(session, event: "login.signedIn")
        return session
    }

    func signUp(fullName: String, email: String, phoneNumber: String, password: String) async throws -> LoginSessionModel {
        let session = try await service.signUp(
            fullName: fullName.trimmingCharacters(in: .whitespaces),
            email: email.trimmingCharacters(in: .whitespaces),
            phoneNumber: phoneNumber,
            password: password
        )
        didChange(session, event: "login.signedUp")
        return session
    }

    func requestPasswordReset(email: String) async throws -> String {
        try await service.requestPasswordReset(email: email)
    }

    func signOut() async {
        await service.signOut()
        didChange(.signedOut, event: "login.signedOut")
    }

    private func didChange(_ session: LoginSessionModel, event: String) {
        let userID = session.user?.id ?? ""
        resolver.track(event, parameters: ["userID": userID])
        resolver.broadcast(.sessionDidChange, payload: [
            "isAuthenticated": String(session.isAuthenticated),
            "userID": userID,
        ])
    }
}
