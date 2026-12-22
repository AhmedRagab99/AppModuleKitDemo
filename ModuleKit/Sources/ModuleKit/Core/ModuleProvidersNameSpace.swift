/// Root namespace that every module extends with its own contract.
///
/// ModuleKit holds only the **protocols**: what a contract looks like, how a module
/// registers its implementation, and how calls are routed. Each feature module owns its
/// **contract** (`CartModule/Sources/CartModule/Contract/CartContract.swift`) next to the
/// implementation, and extends this namespace with it:
/// ```swift
/// CartModulePresentations.cart
/// ModuleProvidersNameSpace.Cart.Screens.cart
/// ```
///
/// Only CartModule opens Cart's screens. Another module reaches Cart only through its logic:
/// it runs `resolver.execute(module: "CartModule", operation:payload:)` and decodes the JSON
/// response into its own model (`Contracts/LogicContract.swift`).
public enum ModuleProvidersNameSpace {}
