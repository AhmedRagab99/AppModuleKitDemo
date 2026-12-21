import CachingModule
import Foundation
import ModuleKit
import Testing
@testable import TelecomModule

private struct FakeLogin: ModuleKitLogicProvider {
    let signedIn: Bool

    func execute(for providers: [LoginModuleLogicProviders], using additionalData: ModuleKitAdditionalData) async throws -> ModuleKitLogicResult<LoginModuleLogicProviders> {
        var result = ModuleKitLogicResult<LoginModuleLogicProviders>()
        for provider in providers {
            switch provider {
            case .isAuthenticated:
                result[provider] = signedIn
            case .currentUser:
                guard signedIn else { throw ModuleKitError.unauthenticated }
                result[provider] = LoginUserModel(id: "u", phoneNumber: "+1 555 0100")
            }
        }
        return result
    }
}

/// Records charges the way PaymentModule would receive them.
private actor ChargeLog {
    var references: [String] = []
    func append(_ reference: String) { references.append(reference) }
}

private struct FakePayment: ModuleKitLogicProvider {
    let log: ChargeLog

    func execute(for providers: [PaymentModuleLogicProviders], using additionalData: ModuleKitAdditionalData) async throws -> ModuleKitLogicResult<PaymentModuleLogicProviders> {
        var result = ModuleKitLogicResult<PaymentModuleLogicProviders>()
        for provider in providers {
            let reference = try additionalData.value(for: PaymentModuleLogicProviders.DataKeys.reference, as: String.self)
            let amount = try additionalData.value(for: PaymentModuleLogicProviders.DataKeys.amount, as: Decimal.self)
            await log.append(reference)
            result[provider] = PaymentReceiptModel(id: "PAY-T", reference: reference, amount: amount)
        }
        return result
    }
}

@Suite("TelecomModule")
@MainActor
struct TelecomModuleTests {
    private func makeTelecom(signedIn: Bool = true, log: ChargeLog = ChargeLog()) async throws -> ModuleKitLogicClient<TelecomModuleLogicProviders> {
        let registry = ModuleRegistry()
        try await registry.registerModule(ModuleDescriptor(id: .login, displayName: "Login", summary: "", systemImage: "person"), for: [FakeLogin(signedIn: signedIn)])
        try await registry.registerModule(ModuleDescriptor(id: .payment, displayName: "Payment", summary: "", systemImage: "creditcard"), for: [FakePayment(log: log)])
        let providers = TelecomModule.makeProviders(resolver: registry.resolver(for: .telecom), cache: InMemoryCacheStore(), networkLatency: .zero)
        try await registry.registerModule(TelecomModule.descriptor, for: providers)
        return registry.rootResolver.logic(TelecomModuleLogicProviders.self)
    }

    @Test("The line belongs to the signed-in user")
    func lineNeedsLogin() async throws {
        let signedOut = try await makeTelecom(signedIn: false)
        await #expect(throws: ModuleKitError.unauthenticated) {
            _ = try await signedOut.execute(.lineBalance, as: TelecomBalanceModel.self)
        }
        let line: TelecomBalanceModel = try await makeTelecom().execute(.lineBalance)
        #expect(line.phoneNumber == "+1 555 0100")
        #expect(line.credit == Decimal(string: "12.50"))
    }

    @Test("Top-ups are charged through PaymentModule's logic, then credited")
    func topUp() async throws {
        let log = ChargeLog()
        let telecom = try await makeTelecom(log: log)
        let line: TelecomBalanceModel = try await telecom.execute(.topUp, using: [TelecomKeys.amount: Decimal(20)])
        #expect(line.credit == Decimal(string: "32.50"))
        #expect(await log.references == ["telecom.topUp"])
    }

    @Test("Subscribing charges the plan and activates it")
    func subscribe() async throws {
        let log = ChargeLog()
        let telecom = try await makeTelecom(log: log)
        let line: TelecomBalanceModel = try await telecom.execute(.subscribe, using: [TelecomKeys.planID: "t-2"])
        #expect(line.activePlanName == "Plus 50 GB")
        #expect(line.dataTotalGB == 50)
        #expect(await log.references == ["telecom.plan.t-2"])
    }
}
