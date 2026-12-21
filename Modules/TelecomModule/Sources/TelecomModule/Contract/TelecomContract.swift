import Foundation
import ModuleKit

// TelecomModule's public contract: what other modules may ask of it.
//
// AppModule searches and deep links into the plans through the shell. A module that uses
// these keeps a mirror of the parts it needs in its own `Consumed/TelecomContract.swift`,
// with the same module id, API names and data keys. Renaming a case or a key here is a
// breaking change for those mirrors.

extension ModuleIdentifier {
    public static let telecom: ModuleIdentifier = "TelecomModule"
}

public enum TelecomModuleLogicProviders: String, LogicProviderApis {
    /// Balance of the signed-in user's line.
    case lineBalance
    case availablePlans
    /// Charges the plan through PaymentModule's logic, then activates it on the line.
    case subscribe
    /// Charges `amount` through PaymentModule's logic, then adds it as credit.
    case topUp

    public static let moduleIdentifier: ModuleIdentifier = .telecom

    public var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .lineBalance, .subscribe, .topUp: TelecomBalanceModel.self
        case .availablePlans: [TelecomPlanModel].self
        }
    }

    public var requiredAdditionalDataKeys: [String] {
        switch self {
        case .subscribe: [DataKeys.planID]
        case .topUp: [DataKeys.amount]
        default: []
        }
    }

    public var additionalDataTypes: [String: any ModuleKitModel.Type] {
        switch self {
        case .subscribe: [DataKeys.planID: String.self]
        case .topUp: [DataKeys.amount: Decimal.self]
        default: [:]
        }
    }

    public enum DataKeys {
        /// `String`
        public static let planID = "telecom.planID"
        /// `Decimal`
        public static let amount = "telecom.amount"
    }
}

public struct TelecomBalanceModel: ModuleKitModel, Hashable {
    public let phoneNumber: String
    public let credit: Decimal
    public let currencyCode: String
    public let dataRemainingGB: Double
    public let dataTotalGB: Double
    public let minutesRemaining: Int
    public let activePlanID: String?
    public let activePlanName: String?
    public let renewsOn: Date?

    public init(phoneNumber: String, credit: Decimal, currencyCode: String, dataRemainingGB: Double, dataTotalGB: Double, minutesRemaining: Int, activePlanID: String?, activePlanName: String?, renewsOn: Date?) {
        self.phoneNumber = phoneNumber
        self.credit = credit
        self.currencyCode = currencyCode
        self.dataRemainingGB = dataRemainingGB
        self.dataTotalGB = dataTotalGB
        self.minutesRemaining = minutesRemaining
        self.activePlanID = activePlanID
        self.activePlanName = activePlanName
        self.renewsOn = renewsOn
    }

    public var dataUsageFraction: Double {
        dataTotalGB > 0 ? max(0, min(1, dataRemainingGB / dataTotalGB)) : 0
    }
}

public struct TelecomPlanModel: ModuleKitModel, Hashable, Identifiable {
    public let id: String
    public let name: String
    public let price: Decimal
    public let dataGB: Double
    public let minutes: Int
    public let validityDays: Int
    public let highlights: [String]
    public let systemImage: String
    public let isPopular: Bool

    public init(id: String, name: String, price: Decimal, dataGB: Double, minutes: Int, validityDays: Int, highlights: [String], systemImage: String, isPopular: Bool) {
        self.id = id
        self.name = name
        self.price = price
        self.dataGB = dataGB
        self.minutes = minutes
        self.validityDays = validityDays
        self.highlights = highlights
        self.systemImage = systemImage
        self.isPopular = isPopular
    }
}

public enum TelecomModulePresentations: PresentationProviderApis {
    case dashboard
    case plans
    case planDetail(planID: String)
    case topUp
    case usage

    public static let moduleIdentifier: ModuleIdentifier = .telecom
}

// MARK: - Feature flags

extension ModuleKitFeatureFlag {
    public static let telecomUsageInsights = ModuleKitFeatureFlag(
        key: "telecom.usageInsights",
        title: "Usage insights",
        summary: "Show the usage history screen on the telecom dashboard.",
        owner: .telecom,
        defaultValue: false
    )
}

extension ModuleProvidersNameSpace {
    public enum Telecom {
        public typealias Logic = TelecomModuleLogicProviders
        public typealias Screens = TelecomModulePresentations
    }
}
