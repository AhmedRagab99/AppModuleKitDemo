import Foundation
import ModuleKit

// TelecomModule's mirror of PaymentModule's contract (PaymentModule/Sources/PaymentModule/
// Contract/PaymentContract.swift): charging plans and top-ups, and the direct payment
// journey used by the plans screen.

extension ModuleIdentifier {
    static let payment: ModuleIdentifier = "PaymentModule"
}

enum PaymentModuleLogicProviders: String, LogicProviderApis {
    /// Charges the default payment method. Requires a signed-in user.
    case makePayment

    static let moduleIdentifier: ModuleIdentifier = .payment

    var moduleProvidersApisTypes: any ModuleKitModel.Type { PaymentReceiptModel.self }

    var requiredAdditionalDataKeys: [String] { [DataKeys.amount, DataKeys.reference] }

    var additionalDataTypes: [String: any ModuleKitModel.Type] {
        [DataKeys.amount: Decimal.self, DataKeys.reference: String.self, DataKeys.summary: String.self, DataKeys.sources: [ModuleIdentifier].self]
    }

    enum DataKeys {
        /// `Decimal`
        static let amount = "payment.amount"
        /// `String`: what is being paid.
        static let reference = "payment.reference"
        /// `String` (optional): shown on the receipt.
        static let summary = "payment.summary"
        /// `[ModuleIdentifier]` (optional): modules whose items are paid for.
        static let sources = "payment.sources"
    }
}

struct PaymentReceiptModel: ModuleKitModel, Hashable {
    let id: String
    let reference: String
    let amount: Decimal
}

enum PaymentModuleJourneys: String, JourneyProviderApis {
    /// Pays `DataKeys.amount` for `DataKeys.reference`. Completes with `PaymentReceiptModel`.
    case directPayment

    static let moduleIdentifier: ModuleIdentifier = .payment
}

extension ModuleKitEvent.Name {
    static let paymentDidComplete: Self = "payment.didComplete"
}
