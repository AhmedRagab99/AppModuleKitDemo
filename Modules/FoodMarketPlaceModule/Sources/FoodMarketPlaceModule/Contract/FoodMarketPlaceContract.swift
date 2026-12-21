import Foundation
import ModuleKit

// FoodMarketPlaceModule's public contract: what other modules may ask of it.
//
// Cart opens the restaurant list from an empty cart; AppModule searches and deep links
// into the menus through the shell. A module that uses these keeps a mirror of the parts
// it needs in its own `Consumed/FoodMarketPlaceContract.swift`, with the same module id,
// API names and data keys. Renaming a case or a key here is a breaking change for those
// mirrors.

extension ModuleIdentifier {
    public static let foodMarketPlace: ModuleIdentifier = "FoodMarketPlaceModule"
}

public enum FoodMarketPlaceModuleLogicProviders: String, LogicProviderApis {
    case nearbyRestaurants
    case restaurantMenu
    /// Orders that are not delivered yet, newest first.
    case activeOrders

    public static let moduleIdentifier: ModuleIdentifier = .foodMarketPlace

    public var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .nearbyRestaurants: [FoodRestaurantModel].self
        case .restaurantMenu: [FoodMenuItemModel].self
        case .activeOrders: [FoodOrderModel].self
        }
    }

    public var requiredAdditionalDataKeys: [String] {
        self == .restaurantMenu ? [DataKeys.restaurantID] : []
    }

    public var additionalDataTypes: [String: any ModuleKitModel.Type] {
        self == .restaurantMenu ? [DataKeys.restaurantID: String.self] : [:]
    }

    public enum DataKeys {
        /// `String`
        public static let restaurantID = "food.restaurantID"
    }
}

public struct FoodRestaurantModel: ModuleKitModel, Hashable, Identifiable {
    public let id: String
    public let name: String
    public let cuisine: String
    public let tagline: String
    public let rating: Double
    public let deliveryTimeMinutes: Int
    public let deliveryFee: Decimal
    public let systemImage: String

    public init(id: String, name: String, cuisine: String, tagline: String, rating: Double, deliveryTimeMinutes: Int, deliveryFee: Decimal, systemImage: String) {
        self.id = id
        self.name = name
        self.cuisine = cuisine
        self.tagline = tagline
        self.rating = rating
        self.deliveryTimeMinutes = deliveryTimeMinutes
        self.deliveryFee = deliveryFee
        self.systemImage = systemImage
    }
}

public struct FoodMenuItemModel: ModuleKitModel, Hashable, Identifiable {
    public let id: String
    public let restaurantID: String
    public let name: String
    public let summary: String
    public let price: Decimal
    public let systemImage: String
    public let isPopular: Bool

    public init(id: String, restaurantID: String, name: String, summary: String, price: Decimal, systemImage: String, isPopular: Bool) {
        self.id = id
        self.restaurantID = restaurantID
        self.name = name
        self.summary = summary
        self.price = price
        self.systemImage = systemImage
        self.isPopular = isPopular
    }
}

public struct FoodOrderModel: ModuleKitModel, Hashable, Identifiable {
    public enum Status: String, ModuleKitModel, Hashable, CaseIterable {
        case confirmed, preparing, onTheWay, delivered
    }

    public let id: String
    public let paymentReceiptID: String
    public let itemsDescription: String
    public let deliveryAddress: String
    public let placedAt: Date
    public let estimatedDelivery: Date
    public var status: Status

    public init(id: String, paymentReceiptID: String, itemsDescription: String, deliveryAddress: String, placedAt: Date, estimatedDelivery: Date, status: Status) {
        self.id = id
        self.paymentReceiptID = paymentReceiptID
        self.itemsDescription = itemsDescription
        self.deliveryAddress = deliveryAddress
        self.placedAt = placedAt
        self.estimatedDelivery = estimatedDelivery
        self.status = status
    }
}

public enum FoodMarketPlaceModulePresentations: PresentationProviderApis {
    case restaurants
    case menu(restaurantID: String)
    case dish(restaurantID: String, itemID: String)
    case orderTracking

    public static let moduleIdentifier: ModuleIdentifier = .foodMarketPlace
}

// MARK: - Feature flags

extension ModuleKitFeatureFlag {
    public static let foodLiveTracking = ModuleKitFeatureFlag(
        key: "food.liveTracking",
        title: "Live order tracking",
        summary: "Show the live tracking screen after a food order.",
        owner: .foodMarketPlace,
        defaultValue: true
    )
}

extension ModuleProvidersNameSpace {
    public enum FoodMarketPlace {
        public typealias Logic = FoodMarketPlaceModuleLogicProviders
        public typealias Screens = FoodMarketPlaceModulePresentations
    }
}
