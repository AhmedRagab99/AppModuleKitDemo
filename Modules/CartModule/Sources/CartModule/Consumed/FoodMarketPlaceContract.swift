import ModuleKit

// CartModule's mirror of FoodMarketPlaceModule's screens (FoodMarketPlaceModule/Sources/
// FoodMarketPlaceModule/Contract/FoodMarketPlaceContract.swift). Declared like the owner's
// enum, without a raw type, so both encode the same way.

extension ModuleIdentifier {
    static let foodMarketPlace: ModuleIdentifier = "FoodMarketPlaceModule"
}

enum FoodMarketPlaceModulePresentations: PresentationProviderApis {
    case restaurants

    static let moduleIdentifier: ModuleIdentifier = .foodMarketPlace
}
