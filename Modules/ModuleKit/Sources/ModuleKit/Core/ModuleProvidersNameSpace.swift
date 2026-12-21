/// Root namespace that every module extends with its own contract.
///
/// ModuleKit holds only the **protocols**: what a contract looks like, how a module
/// registers its implementation, and how calls are routed. Each feature module owns its
/// **contract** (`CartModule/Sources/CartModule/Contract/CartContract.swift`) next to the
/// implementation, and extends this namespace with it:
/// ```swift
/// CartModuleLogicProviders.addToCart
/// ModuleProvidersNameSpace.Cart.Logic.addToCart
/// ```
///
/// A module that uses Cart cannot import CartModule, so it declares a **mirror** of the
/// parts it needs in its `Consumed/` folder: the same module id, API names and data keys,
/// and its own `Codable` models with the fields it reads. The registry routes each call by
/// module id and API name, and `ModuleKitCodableBridge` converts the models between the
/// two copies.
public enum ModuleProvidersNameSpace {}
