import ModuleKit

// AppModule's mirror of CartModule's contract (CartModule/Sources/CartModule/Contract/
// CartContract.swift): the item count shown on the Cart tab's badge.

extension ModuleIdentifier {
    static let cart: ModuleIdentifier = "CartModule"
}

enum CartModuleLogicProviders: String, LogicProviderApis {
    case itemCount

    static let moduleIdentifier: ModuleIdentifier = .cart

    var moduleProvidersApisTypes: any ModuleKitModel.Type { Int.self }
}

extension ModuleKitEvent.Name {
    static let cartDidChange: Self = "cart.didChange"
}
