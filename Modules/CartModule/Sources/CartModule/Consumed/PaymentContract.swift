import Foundation
import ModuleKit

// CartModule's mirror of PaymentModule's contract (PaymentModule/Sources/PaymentModule/
// Contract/PaymentContract.swift): the checkout journey and the receipt fields Cart shows.

extension ModuleIdentifier {
    static let payment: ModuleIdentifier = "PaymentModule"
}

enum PaymentModuleJourneys: String, JourneyProviderApis {
    /// Pays the current cart. Completes with `PaymentReceiptModel`.
    case checkout

    static let moduleIdentifier: ModuleIdentifier = .payment
}

struct PaymentReceiptModel: ModuleKitModel, Hashable {
    let id: String
    let amount: Decimal
    let currencyCode: String
    let methodTitle: String
}
