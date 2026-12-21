import CachingModule
import Foundation
import ModuleKit
import NetworkingModule

/// Saved payment methods, receipts and the charge API.
actor PaymentService {
    private struct Stored: Codable, Sendable {
        var methods: [PaymentMethodModel]
        var receipts: [PaymentReceiptModel]
    }

    private static let cacheKey = "wallet"
    static let currencyCode = "USD"

    private let client: APIClient
    private let cache: any CacheStore
    private var stored: Stored?

    init(client: APIClient, cache: any CacheStore) {
        self.client = client
        self.cache = cache
    }

    func methods(includeApplePay: Bool) async -> [PaymentMethodModel] {
        await load().methods.filter { includeApplePay || $0.kind != .applePay }
    }

    func receipts() async -> [PaymentReceiptModel] {
        await load().receipts
    }

    func setDefault(methodID: String) async {
        var stored = await load()
        for index in stored.methods.indices {
            stored.methods[index].isDefault = stored.methods[index].id == methodID
        }
        await save(stored)
    }

    func addCard(holder: String, number: String, expiry: String) async throws -> PaymentMethodModel {
        let digits = number.filter(\.isNumber)
        guard holder.trimmingCharacters(in: .whitespaces).count >= 2 else { throw ModuleKitError.failure("Enter the name on the card.") }
        guard digits.count == 16 else { throw ModuleKitError.failure("Card numbers have 16 digits.") }
        guard expiry.range(of: #"^(0[1-9]|1[0-2])/\d{2}$"#, options: .regularExpression) != nil else {
            throw ModuleKitError.failure("Use MM/YY for the expiry date.")
        }
        let brand = digits.hasPrefix("4") ? "Visa" : digits.hasPrefix("5") ? "Mastercard" : "Card"
        let card = PaymentMethodModel(
            id: "card-\(digits.suffix(4))-\(UUID().uuidString.prefix(4))",
            kind: .card,
            title: "\(brand) •••• \(digits.suffix(4))",
            detail: "\(holder) · expires \(expiry)",
            systemImage: "creditcard.fill",
            isDefault: false
        )
        var stored = await load()
        stored.methods.append(card)
        await save(stored)
        return card
    }

    /// Charges `method` through the payments API and records the receipt.
    func charge(amount: Decimal, reference: String, summary: String, method: PaymentMethodModel, payerName: String, sources: [ModuleIdentifier]) async throws -> PaymentReceiptModel {
        let response = try await client.send(PaymentAPI.charge(PaymentAPI.ChargeRequest(
            amount: amount,
            currencyCode: Self.currencyCode,
            reference: reference,
            methodID: method.id
        )))
        let receipt = PaymentReceiptModel(
            id: response.id,
            reference: reference,
            summary: summary,
            amount: amount,
            currencyCode: Self.currencyCode,
            methodTitle: method.title,
            payerName: payerName,
            sources: sources,
            date: response.date
        )
        var stored = await load()
        stored.receipts.insert(receipt, at: 0)
        await save(stored)
        return receipt
    }

    func reset() {
        stored = nil
    }

    private func load() async -> Stored {
        if let stored { return stored }
        let value = await cache.value(forKey: Self.cacheKey, as: Stored.self) ?? Stored(methods: Self.starterMethods, receipts: [])
        // The actor ran other calls while this one waited for the cache. If one of them
        // already loaded (and maybe changed) the data, keep that newer state.
        if let stored { return stored }
        stored = value
        return value
    }

    private func save(_ value: Stored) async {
        stored = value
        await cache.setValue(value, forKey: Self.cacheKey)
    }

    private static let starterMethods = [
        PaymentMethodModel(id: "card-4242", kind: .card, title: "Visa •••• 4242", detail: "Alex Morgan · expires 08/29", systemImage: "creditcard.fill", isDefault: true),
        PaymentMethodModel(id: "apple-pay", kind: .applePay, title: "Apple Pay", detail: "Pay with Face ID", systemImage: "apple.logo", isDefault: false),
        PaymentMethodModel(id: "wallet", kind: .wallet, title: "AppModuleKit Wallet", detail: "Balance $250.00", systemImage: "wallet.pass.fill", isDefault: false),
    ]
}

/// Charging is a use case of its own: it is shared by the payment page and the logic provider.
struct MakePaymentUseCase: Sendable {
    let service: PaymentService
    let resolver: any ModuleKitResolver

    func makePayment(amount: Decimal, reference: String, summary: String, methodID: String?, sources: [ModuleIdentifier]) async throws -> PaymentReceiptModel {
        guard amount > 0 else { throw ModuleKitError.failure("Nothing to pay.") }

        // Login logic: payments need a signed-in payer.
        let payer = try await resolver.login.currentUser()

        let methods = await service.methods(includeApplePay: resolver.isEnabled(.paymentApplePay))
        guard let method = methods.first(where: { $0.id == methodID }) ?? methods.first(where: \.isDefault) ?? methods.first else {
            throw ModuleKitError.failure("Add a payment method first.")
        }

        do {
            let receipt = try await service.charge(amount: amount, reference: reference, summary: summary, method: method, payerName: payer.fullName, sources: sources)
            resolver.track("payment.succeeded", parameters: ["reference": reference, "amount": "\(amount)", "method": method.kind.rawValue])
            resolver.broadcast(.paymentDidComplete, payload: [
                "receiptID": receipt.id,
                "reference": reference,
                "amount": "\(amount)",
                "sources": sources.map(\.rawValue).joined(separator: ","),
            ])
            return receipt
        } catch {
            resolver.track("payment.failed", category: .error, parameters: ["reference": reference, "error": error.localizedDescription])
            throw error
        }
    }
}
