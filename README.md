# AppModuleKit Demo

An iOS super-app (iOS 16+) built from independent Swift packages. Each feature is its own
module and its own git repository, linked here as a git submodule. Modules never import
each other: they share logic, screens and flows only through **ModuleKit**, the interface
library every module depends on.

```text
Clone the app  →  you get App/ + project.yml
Init submodules →  you get every module under Modules/
```

## Contents

- [Quick start](#quick-start)
- [Repository layout](#repository-layout)
- [The dependency rule](#the-dependency-rule)
- [How modules share logic](#how-modules-share-logic)
- [Registering modules](#registering-modules)
- [ModuleKit protocols](#modulekit-protocols)
- [The modules](#the-modules)
- [Contract checks](#contract-checks)
- [SPM runners](#spm-runners)
- [Deep links, feature flags and events](#deep-links-feature-flags-and-events)
- [Adding a module](#adding-a-module)
- [Working with submodules](#working-with-submodules)

## Quick start

Requirements: Xcode 16 or later, [XcodeGen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`).

```bash
git clone --recurse-submodules https://github.com/AhmedRagab99/AppModuleKitDemo.git
cd AppModuleKitDemo
xcodegen generate          # creates AppModuleKitDemo.xcodeproj from project.yml
open AppModuleKitDemo.xcodeproj
```

Run the **AppModuleKit** scheme on an iPhone simulator. To sign in, tap **Use the demo
account** on the sign-in screen (`demo@appmodulekit.dev` / `password123`).

To start the app on a given screen, add a launch argument to the scheme:
`-openURL appmodulekit://ecommerce/product/p-101` (any link from
[Deep links](#deep-links-feature-flags-and-events)). From the command line:

```bash
xcrun simctl launch booted dev.appmodulekit.demo -openURL appmodulekit://cart
```

`xcrun simctl openurl booted appmodulekit://cart` works too, but iOS first asks
"Open in AppModuleKit?" and waits for a tap.

## Repository layout

```text
AppModuleKitDemo/                 ← this repo: the Application only
├── App/                          ← @main app: lists the modules and hands them to AppModule
├── project.yml                   ← XcodeGen spec (iOS target, links every module package)
├── scripts/test-all.sh           ← runs `swift test` in every module
└── Modules/                      ← one git submodule per package
    ├── ModuleKit/                ← interfaces: provider protocols, registry, routing
    ├── CachingModule/            ← shared: memory/disk cache, preferences
    ├── NetworkingModule/         ← shared: API client, stub transport
    ├── NavigationModule/         ← shared: Router, navigation containers
    ├── LoginModule/              ← feature (+ Runner/)
    ├── CartModule/               ← feature
    ├── PaymentModule/            ← feature
    ├── ECommerceModule/          ← feature (+ Runner/)
    ├── FoodMarketPlaceModule/    ← feature
    ├── TelecomModule/            ← feature
    └── AppModule/                ← the shell: startup, tabs, home, search, settings
```

Inside every feature module:

```text
Sources/<Module>/
├── <Module>.swift     ← public entry type: descriptor + makeProviders(resolver:)
├── Contract/          ← PUBLIC: what other modules may ask of this module
├── Consumed/          ← internal: this module's mirrors of the contracts it uses
├── Domain/            ← use cases, services, repositories
├── Providers/         ← implementations of the ModuleKit provider protocols
└── UI/                ← SwiftUI screens (2–5 per module)
```

## The dependency rule

```text
                ┌───────────────── App target ─────────────────┐
                │ imports every feature module + AppModule      │
                └───────────────────────┬───────────────────────┘
                                        │ registers them
     ┌──────────┬──────────┬────────────┼───────────┬───────────┬───────────┐
   Login      Cart     Payment      ECommerce     Food      Telecom     AppModule
     └──────────┴──────────┴────────────┼───────────┴───────────┴───────────┘
                     each depends ONLY on ↓ (never on another feature module)
              ModuleKit · CachingModule · NetworkingModule · NavigationModule
```

- A feature module's `Package.swift` lists only ModuleKit and shared modules.
- ModuleKit has no dependencies and knows no feature module. It defines only one
  module id, `.application`.
- The App target is the only code that names every module.

## How modules share logic

Each module owns its contract. A module that uses it declares a **mirror** of the parts it
needs, because it cannot import the owner. ModuleKit routes each call by **module id and
API name**, and moves models between the two copies through `Codable`.

### 1. The owner declares its contract

`Modules/CartModule/Sources/CartModule/Contract/CartContract.swift`:

```swift
extension ModuleIdentifier {
    public static let cart: ModuleIdentifier = "CartModule"
}

public enum CartModuleLogicProviders: String, LogicProviderApis {
    case addToCart, removeItems, fetchCart, updateQuantity, clearCart, itemCount

    public static let moduleIdentifier: ModuleIdentifier = .cart

    public var moduleProvidersApisTypes: any ModuleKitModel.Type {   // the output of each API
        switch self {
        case .addToCart: AddToCartModuleModel.self
        case .removeItems: String.self
        case .fetchCart, .updateQuantity, .clearCart: CartSummaryModel.self
        case .itemCount: Int.self
        }
    }

    public enum DataKeys {
        public static let item = "cart.item"      // CartItemModel
        // ...
    }
}
```

### 2. The owner implements it

`Modules/CartModule/Sources/CartModule/Providers/CartModuleKitLogicProviderImpl.swift`:

```swift
struct CartModuleKitLogicProviderImpl: ModuleKitLogicProvider {
    func execute(for providers: [CartModuleLogicProviders], using additionalData: ModuleKitAdditionalData)
        async throws -> ModuleKitLogicResult<CartModuleLogicProviders> {
        // each API runs its use case: AddToCartUseCase, RemoveItemsUseCase, ...
    }
}
```

### 3. A consumer declares a mirror

`Modules/ECommerceModule/Sources/ECommerceModule/Consumed/CartContract.swift`. These are
the same module id, API names and data keys, and its own models with the fields it uses:

```swift
enum CartModuleLogicProviders: String, LogicProviderApis {   // internal to ECommerceModule
    case addToCart, itemCount
    static let moduleIdentifier: ModuleIdentifier = "CartModule"
    var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .addToCart: AddToCartModuleModel.self
        case .itemCount: Int.self
        }
    }
    enum DataKeys { static let item = "cart.item" }
}

struct AddToCartModuleModel: ModuleKitModel { let message: String }   // only what the shop shows
```

### 4. The consumer calls it through ModuleKit

```swift
// ECommerceModule, product screen: no `import CartModule` anywhere.
let added: AddToCartModuleModel = try await resolver.logic(CartModuleLogicProviders.self)
    .execute(.addToCart, using: [CartModuleLogicProviders.DataKeys.item: item])
```

What happens:

1. `ModuleKitLogicClient` finds the logic provider registered by `"CartModule"` that
   implements `addToCart`.
2. It checks the required keys of both copies of the contract.
3. It runs Cart's implementation with Cart's own enum case.
4. It checks that the output is the type Cart declared.
5. It converts Cart's `AddToCartModuleModel` into ECommerce's copy with JSON.
6. It records a `.logic` analytics event (`ECommerceModule → CartModule.addToCart`).

Inputs cross the same way: ECommerce's `CartItemModel` is converted to Cart's when Cart
reads `additionalData`.

### Cart ⇄ ECommerce, both directions

| Direction | Call | Where |
| --- | --- | --- |
| ECommerce → Cart | `CartModuleLogicProviders.addToCart` | product screen "Add to cart" |
| ECommerce → Cart | `CartModuleLogicProviders.itemCount` | cart badge in the shop toolbar |
| Cart → ECommerce | `ECommerceModuleLogicProviders.featuredProducts` | "Recommended from the shop" on the cart screen (`RecommendationsUseCase`) |
| Cart → ECommerce | `ECommerceModulePresentations.productDetail(productID:)` | tapping a recommendation |
| Payment → Cart | `addToCart`, `removeItems`, `fetchCart`, `clearCart` | add-ons on the payment page |
| every module → Login | `currentSession`, `currentUser`, `accessToken`, ... | sessions, payer, delivery address, API tokens |

Screens and journeys work the same way. `PresentationProviderApis` and
`JourneyProviderApis` are `Codable`, so `router.push(screen: CartModulePresentations.cart)`
or `router.startJourney(PaymentModuleJourneys.checkout)` with a mirror enum is converted to
the owner's enum and drawn by the owner's provider.

Mirror rules:

- Keep the owner's module id, case names, data keys and the enum's form (`String` raw
  values or no raw type).
- A mirror model may leave out fields it does not read. Every field it declares must exist
  in the owner's model or be optional.
- A model the consumer *sends* (like `CartItemModel`) must carry every field the owner requires.

## Registering modules

Every module exposes one entry type that conforms to `ModuleKitModule`:

```swift
public enum CartModule: ModuleKitModule {
    public static let descriptor = ModuleDescriptor(id: .cart, displayName: "Cart", ...,
                                                    featureFlags: [.cartExpressCheckout])
    public static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider] {
        [CartModuleKitLogicProviderImpl(...), CartModulePresentationProvider(...), ...]
    }
}
```

The App target lists the modules in its `init` and hands them to AppModule
(`App/AppModuleKitDemoApp.swift`):

```swift
init() {
    let bootstrap = AppModuleBootstrap(modules: [
        LoginModule.self, CartModule.self, PaymentModule.self,
        ECommerceModule.self, FoodMarketPlaceModule.self, TelecomModule.self,
    ])
    _bootstrap = StateObject(wrappedValue: bootstrap)
}
```

`AppModuleBootstrap` (`Modules/AppModule/Sources/AppModule/Startup/`) runs the startup:

1. It creates the `ModuleRegistry` and registers the Application's own providers
   (`ConsoleAnalyticsProvider`).
2. It calls `registry.registerModule(module)` for each module. Each module builds its
   providers with a resolver scoped to itself, and the registry checks that each contract
   names the registering module as its owner and that no API name is registered twice.
3. It registers AppModule, the shell.
4. In debug builds, it checks every module's mirrors against the real owners.
5. It broadcasts `app.didLaunch` and shows `AppModulePresentations.root`.

Registration order does not matter. Modules keep their resolver and look the other
modules up when they call them, so cycles like Cart ⇄ Payment and Cart ⇄ ECommerce are fine.

## ModuleKit protocols

| Protocol | What it is for | Example |
| --- | --- | --- |
| `LogicProviderApis` + `ModuleKitLogicProvider` | business operations other modules run | `CartModuleLogicProviders.addToCart` |
| `PresentationProviderApis` + `ModuleKitPresentationProvider` | screens other modules push | `ECommerceModulePresentations.productDetail` |
| `JourneyProviderApis` + `ModuleKitJourneyProvider` | multi-step flows with an outcome | `LoginModuleJourneys.signIn`, `PaymentModuleJourneys.checkout` |
| `ModuleKitAnalyticsProvider` | analytics destinations (fan-out) | console log, AppModule's activity feed |
| `ModuleKitDeepLinkProvider` | the module's slice of `appmodulekit://` | `appmodulekit://food/restaurant/r-1` |
| `ModuleKitFeatureFlagProvider` / `ModuleKitMutableFeatureFlagProvider` | flag values and overrides | AppModule's settings toggles |
| `ModuleKitLifecycleProvider` | react to events in the logic layer | Food places an order on `payment.didComplete` |
| `ModuleKitWidgetProvider` | cards on the home dashboard | cart total, mobile balance, live order |
| `ModuleKitSearchProvider` | results in the global search | products, restaurants, plans |
| `ModuleKitRegistry` / `ModuleKitResolver` | caller side / module side of the registry | `registerModule`, `resolver.logic(...)` |
| `ModuleKitContractUsage` | a module's declared use of another contract | `.logic(LoginModuleLogicProviders.self)` |

## The modules

| Module | Screens | Owns | Uses (through its mirrors) |
| --- | --- | --- | --- |
| **LoginModule** | account, sign in, sign up, forgot password | session, user, token; `signIn` journey | — |
| **CartModule** | cart (with shop recommendations), item editor, checkout review | `addToCart`, `removeItems`, `fetchCart`, ... | Login, Payment checkout journey, ECommerce logic and screens, Food screens |
| **PaymentModule** | payment page, methods, add card, history, receipt | `makePayment`, receipts; `checkout` and `directPayment` journeys | Login, Cart logic |
| **ECommerceModule** | catalog, product detail, search, wishlist | products, search | Login, Cart logic and screen |
| **FoodMarketPlaceModule** | restaurants, menu, dish, order tracking | restaurants, menus, orders | Login, Cart logic and screen, Payment event |
| **TelecomModule** | dashboard, plans, plan detail, top-up, usage | balance, plans, top-up | Login, Payment logic and journey |
| **AppModule** | home, search, activity, settings, module catalog | startup (`AppModuleBootstrap`), the shell | Login, Cart item count |

Shared modules: **CachingModule** (actor-based memory and disk caches, preferences),
**NetworkingModule** (`APIClient` with interceptors and a `StubTransport` serving each
module's demo backend) and **NavigationModule** (`Router` with `push(screen:)` and
`startJourney`).

## Contract checks

A mirror can drift from its owner, for example when a field is renamed in CartModule. To
catch that, each module lists the contracts it uses in
`Sources/<Module>/Consumed/ConsumedContracts.swift`:

```swift
extension CartModule {
    public static let consumedContracts: [ModuleKitContractUsage] = [
        .logic(LoginModuleLogicProviders.self),
        .logic(ECommerceModuleLogicProviders.self),
        .screens([ECommerceModulePresentations.catalog, .productDetail(productID: "sample")]),
        .journeys([PaymentModuleJourneys.checkout]),
    ]
}
```

`resolver.verifyContracts(usedBy: CartModule.self)` compares each mirror with the
registered owner. It checks that:

- every API exists,
- the owner's required keys are listed,
- outputs and declared inputs convert between the two copies of each model,
- every screen and journey can be opened.

Models are compared without real data: ModuleKit builds a placeholder value of the
sender's type and decodes the receiver's type from it. In debug builds
`AppModuleBootstrap` runs the check at launch and logs a fault for each mismatch, such as
`PaymentModule → LoginModule.currentUser output: missing "loyaltyTier"`.

## SPM runners

LoginModule and ECommerceModule each have a `Runner/` folder: a small iOS app that runs the
module on its own.

```bash
cd Modules/ECommerceModule/Runner && xcodegen generate && open ECommerceModuleRunner.xcodeproj
```

- **ECommerceModuleRunner** registers ECommerceModule with mocks of Login and Cart
  (`Runner/Sources/Mocks/`). The mocks are registered under the real ids, `"LoginModule"`
  and `"CartModule"`. The runner has its own copy of those two contracts, and its Runner tab
  shows whether the mocks match what ECommerceModule expects.
- **LoginModuleRunner** registers the real LoginModule and a mock consumer module that
  starts the sign-in journey and calls each Login API, like any other module would.

## Deep links, feature flags and events

**Deep links** (`appmodulekit://`, handled by each module's deep link provider):

| Module | Links |
| --- | --- |
| AppModule | `app/search`, `app/activity`, `app/settings`, `app/modules` |
| Login | `login/account`, `login/sign-in` |
| Cart | `cart`, `cart/checkout` |
| Payment | `payment/methods`, `payment/history` |
| ECommerce | `ecommerce`, `ecommerce/product/p-101`, `ecommerce/search`, `ecommerce/wishlist` |
| Food | `food`, `food/restaurant/r-1`, `food/orders` |
| Telecom | `telecom`, `telecom/plans`, `telecom/topup` |

**Feature flags** are declared by their owner in `ModuleDescriptor.featureFlags`. AppModule's
settings list every registered module's flags and can override them: `cart.expressCheckout`,
`payment.applePay`, `eCommerce.wishlist`, `food.liveTracking`, `telecom.usageInsights`.

**Events**: ModuleKit names the app-wide ones (`app.didLaunch`, `app.didBecomeActive`,
`app.didEnterBackground`, `app.featureFlagsDidChange`, `app.cachesDidClear`,
`registry.moduleDidRegister`). Each module names its own in its contract
(`login.sessionDidChange`, `cart.didChange`, `payment.didComplete`), and listeners
declare the names they listen to in their mirrors.

## Adding a module

1. Create a package that depends only on ModuleKit and the shared modules, with
   `platforms: [.iOS(.v16)]`.
2. Declare its contract in `Sources/<Module>/Contract/`: a `ModuleIdentifier` constant, a
   `LogicProviderApis` enum with its models and data keys, and screen and journey enums if
   it has them.
3. Implement the providers and a `ModuleKitModule` entry type.
4. To use another module, add a mirror in `Consumed/` and list it in `consumedContracts`.
5. Make it a git repository and add it as a submodule under `Modules/`.
6. Add it to `project.yml` (`packages` and the target's `dependencies`) and to the module
   list in `App/AppModuleKitDemoApp.swift`.

## Working with submodules

Each folder under `Modules/` is its own repository. Day to day:

```bash
git submodule update --init --recursive      # after cloning without --recurse-submodules
git submodule update --remote --merge        # pull the latest commit of every module

cd Modules/CartModule                        # work inside a module like any repo
git checkout -b feature/recommendations
git commit -am "Recommend shop products in the cart" && git push

cd ../.. && git add Modules/CartModule       # record the module's new commit in the app
git commit -m "Bump CartModule"
```

Run every module's tests with `scripts/test-all.sh`.
