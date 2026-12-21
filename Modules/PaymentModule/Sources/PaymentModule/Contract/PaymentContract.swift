import Foundation
import ModuleKit

// PaymentModule's public contract: what other modules may ask of it.
//
// Cart starts the checkout journey, Telecom charges plans and top-ups, FoodMarketPlace
// listens for completed payments. None of them imports PaymentModule: each keeps a mirror
// of the parts it uses in its own `Consumed/PaymentContract.swift`, with the same module
// id, API names and data keys. Renaming a case or a key here is a breaking change for
// those mirrors.

extension ModuleIdentifier {
    public static let payment: ModuleIdentifier = "PaymentModule"
}

// MARK: - Logic

public enum PaymentModuleLogicProviders: String, LogicProviderApis {
    /// Charges the default (or given) payment method. Requires a signed-in user.
    case makePayment
    case availablePaymentMethods
    /// Newest first.
    case transactionHistory

    public static let moduleIdentifier: ModuleIdentifier = .payment

    public var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .makePayment: PaymentReceiptModel.self
        case .availablePaymentMethods: [PaymentMethodModel].self
        case .transactionHistory: [PaymentReceiptModel].self
        }
    }

    public var requiredAdditionalDataKeys: [String] {
        switch self {
        case .makePayment: [DataKeys.amount, DataKeys.reference]
        default: []
        }
    }

    public var additionalDataTypes: [String: any ModuleKitModel.Type] {
        switch self {
        case .makePayment:
            [
                DataKeys.amount: Decimal.self,
                DataKeys.reference: String.self,
                DataKeys.summary: String.self,
                DataKeys.methodID: String.self,
                DataKeys.sources: [ModuleIdentifier].self,
            ]
        default: [:]
        }
    }

    public enum DataKeys {
        /// `Decimal`
        public static let amount = "payment.amount"
        /// `String`: what is being paid (`"cart"`, `"telecom.topUp"`...).
        public static let reference = "payment.reference"
        /// `String` (optional): shown on the receipt.
        public static let summary = "payment.summary"
        /// `String` (optional): id of the method to charge, default method otherwise.
        public static let methodID = "payment.methodID"
        /// `[ModuleIdentifier]` (optional): modules whose items are paid for.
        public static let sources = "payment.sources"
    }
}

// MARK: - Models

public struct PaymentMethodModel: ModuleKitModel, Hashable, Identifiable {
    public enum Kind: String, ModuleKitModel, Hashable {
        case card, applePay, wallet
    }

    public let id: String
    public let kind: Kind
    public var title: String
    public var detail: String
    public var systemImage: String
    public var isDefault: Bool

    public init(id: String, kind: Kind, title: String, detail: String, systemImage: String, isDefault: Bool) {
        self.id = id
        self.kind = kind
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.isDefault = isDefault
    }
}

public struct PaymentReceiptModel: ModuleKitModel, Hashable, Identifiable {
    public let id: String
    public let reference: String
    public let summary: String
    public let amount: Decimal
    public let currencyCode: String
    public let methodTitle: String
    public let payerName: String
    public let sources: [ModuleIdentifier]
    public let date: Date

    public init(id: String, reference: String, summary: String, amount: Decimal, currencyCode: String, methodTitle: String, payerName: String, sources: [ModuleIdentifier], date: Date) {
        self.id = id
        self.reference = reference
        self.summary = summary
        self.amount = amount
        self.currencyCode = currencyCode
        self.methodTitle = methodTitle
        self.payerName = payerName
        self.sources = sources
        self.date = date
    }
}

// MARK: - Screens & journeys

public enum PaymentModulePresentations: String, PresentationProviderApis {
    case paymentMethods
    case addCard
    case transactionHistory

    public static let moduleIdentifier: ModuleIdentifier = .payment
}

public enum PaymentModuleJourneys: String, JourneyProviderApis {
    /// Pays the current cart. Completes with `PaymentReceiptModel`.
    case checkout
    /// Pays `DataKeys.amount` for `DataKeys.reference`. Completes with `PaymentReceiptModel`.
    case directPayment

    public static let moduleIdentifier: ModuleIdentifier = .payment
}

// MARK: - Events

extension ModuleKitEvent.Name {
    /// payload: `receiptID`, `reference`, `amount`, `sources` (comma separated module ids).
    public static let paymentDidComplete: Self = "payment.didComplete"
}

// MARK: - Feature flags

extension ModuleKitFeatureFlag {
    public static let paymentApplePay = ModuleKitFeatureFlag(
        key: "payment.applePay",
        title: "Apple Pay",
        summary: "Offer Apple Pay on the payment page.",
        owner: .payment,
        defaultValue: true
    )
}

extension ModuleProvidersNameSpace {
    public enum Payment {
        public typealias Logic = PaymentModuleLogicProviders
        public typealias Screens = PaymentModulePresentations
        public typealias Journeys = PaymentModuleJourneys
    }
}
