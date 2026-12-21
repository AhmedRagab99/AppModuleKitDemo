import CachingModule
import Foundation
import ModuleKit
import NetworkingModule

/// Line balances (one per phone number) and the plan catalog.
actor TelecomService {
    private let client: APIClient
    private let cache: any CacheStore
    private var lines: [String: TelecomBalanceModel] = [:]

    init(client: APIClient, cache: any CacheStore) {
        self.client = client
        self.cache = cache
    }

    func plans() async throws -> [TelecomPlanModel] {
        let client = client
        return try await cache.value(forKey: "plans", expiresIn: 3_600) {
            try await client.send(Endpoint<[TelecomPlanModel]>(path: "/plans"))
        }
    }

    func plan(id: String) async throws -> TelecomPlanModel {
        guard let plan = try await plans().first(where: { $0.id == id }) else {
            throw ModuleKitError.failure("This plan is not available anymore.")
        }
        return plan
    }

    func balance(for phoneNumber: String) async -> TelecomBalanceModel {
        if let line = lines[phoneNumber] { return line }
        let stored = await cache.value(forKey: key(phoneNumber), as: TelecomBalanceModel.self) ?? Self.starterLine(phoneNumber)
        // The actor ran other calls while this one waited for the cache. If one of them
        // already loaded (and maybe changed) the line, keep that newer state.
        if let line = lines[phoneNumber] { return line }
        lines[phoneNumber] = stored
        return stored
    }

    func activate(_ plan: TelecomPlanModel, for phoneNumber: String, now: Date = Date()) async -> TelecomBalanceModel {
        let line = await balance(for: phoneNumber)
        return await save(TelecomBalanceModel(
            phoneNumber: phoneNumber,
            credit: line.credit,
            currencyCode: line.currencyCode,
            dataRemainingGB: plan.dataGB,
            dataTotalGB: plan.dataGB,
            minutesRemaining: plan.minutes,
            activePlanID: plan.id,
            activePlanName: plan.name,
            renewsOn: now.addingTimeInterval(TimeInterval(plan.validityDays) * 86_400)
        ))
    }

    func addCredit(_ amount: Decimal, for phoneNumber: String) async -> TelecomBalanceModel {
        let line = await balance(for: phoneNumber)
        return await save(TelecomBalanceModel(
            phoneNumber: phoneNumber,
            credit: line.credit + amount,
            currencyCode: line.currencyCode,
            dataRemainingGB: line.dataRemainingGB,
            dataTotalGB: line.dataTotalGB,
            minutesRemaining: line.minutesRemaining,
            activePlanID: line.activePlanID,
            activePlanName: line.activePlanName,
            renewsOn: line.renewsOn
        ))
    }

    /// Daily data usage of the last seven days (demo values derived from the number).
    func dailyUsage(for phoneNumber: String, now: Date = Date()) -> [(day: Date, gigabytes: Double)] {
        let seed = phoneNumber.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return (0..<7).reversed().map { offset in
            let day = Calendar.current.date(byAdding: .day, value: -offset, to: now) ?? now
            let gigabytes = Double((seed * (offset + 3)) % 17 + 3) / 10
            return (day, gigabytes)
        }
    }

    func reset() {
        lines.removeAll()
    }

    private func save(_ line: TelecomBalanceModel) async -> TelecomBalanceModel {
        lines[line.phoneNumber] = line
        await cache.setValue(line, forKey: key(line.phoneNumber))
        return line
    }

    private func key(_ phoneNumber: String) -> String {
        "line-" + phoneNumber.filter(\.isNumber)
    }

    private static func starterLine(_ phoneNumber: String) -> TelecomBalanceModel {
        TelecomBalanceModel(
            phoneNumber: phoneNumber,
            credit: Decimal(string: "12.50")!,
            currencyCode: "USD",
            dataRemainingGB: 3.2,
            dataTotalGB: 10,
            minutesRemaining: 240,
            activePlanID: "t-1",
            activePlanName: "Starter 10 GB",
            renewsOn: Date().addingTimeInterval(12 * 86_400)
        )
    }
}

/// Telecom's use cases. Both charge through PaymentModule's *logic* (no UI) and use
/// LoginModule's logic to find the user's phone number.
struct TelecomUseCases: Sendable {
    let service: TelecomService
    let resolver: any ModuleKitResolver

    /// Login logic: the line belongs to the signed-in user.
    func phoneNumber() async throws -> String {
        try await resolver.login.currentUser().phoneNumber
    }

    func lineBalance() async throws -> TelecomBalanceModel {
        await service.balance(for: try await phoneNumber())
    }

    func subscribe(planID: String) async throws -> TelecomBalanceModel {
        let phone = try await phoneNumber()
        let plan = try await service.plan(id: planID)
        _ = try await charge(plan.price, reference: "telecom.plan.\(plan.id)", summary: "Mobile plan · \(plan.name)")
        return await activate(plan, phone: phone)
    }

    /// Activates a plan already paid with PaymentModule's direct-payment journey.
    func activate(_ plan: TelecomPlanModel, phone: String) async -> TelecomBalanceModel {
        let line = await service.activate(plan, for: phone)
        resolver.track("telecom.planActivated", parameters: ["planID": plan.id])
        return line
    }

    func topUp(amount: Decimal) async throws -> TelecomBalanceModel {
        let phone = try await phoneNumber()
        _ = try await charge(amount, reference: "telecom.topUp", summary: "Mobile top-up · \(phone)")
        let line = await service.addCredit(amount, for: phone)
        resolver.track("telecom.toppedUp", parameters: ["amount": "\(amount)"])
        return line
    }

    private func charge(_ amount: Decimal, reference: String, summary: String) async throws -> PaymentReceiptModel {
        try await resolver.logic(PaymentModuleLogicProviders.self).execute(
            .makePayment,
            using: [
                PaymentModuleLogicProviders.DataKeys.amount: amount,
                PaymentModuleLogicProviders.DataKeys.reference: reference,
                PaymentModuleLogicProviders.DataKeys.summary: summary,
                PaymentModuleLogicProviders.DataKeys.sources: [ModuleIdentifier.telecom],
            ]
        )
    }
}
