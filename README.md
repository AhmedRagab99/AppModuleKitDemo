# AppModuleKit Demo

An iOS super-app (iOS 16+) built from independent Swift packages. Each feature is its own
module: its own Swift package in its own folder of this monorepo. Modules never import
each other: the only thing one module asks of another is its **logic**, run by name through
**ModuleKit**, the interface library every module depends on. Each module shows only its
own screens.

Everything lives in this one repository, on the same commits: the app and every module are
folders of `main`. To work on part of it, check out only the modules you need with git sparse
checkout (`scripts/modules.sh use CartModule`), the monorepo way of picking a few modules
without separate repositories or submodules:

```text
git clone                          →  the app and every module folder
scripts/modules.sh use CartModule  →  only CartModule and the modules it depends on
scripts/modules.sh app             →  App/ and every module (what the app needs to build)
```

## Contents

- [Quick start](#quick-start)
- [Repository layout](#repository-layout)
- [The dependency rule](#the-dependency-rule)
- [How modules share logic](#how-modules-share-logic)
- [Registering modules](#registering-modules)
- [ModuleKit protocols](#modulekit-protocols)
- [The modules](#the-modules)
- [SPM runners](#spm-runners)
- [Deep links and feature flags](#deep-links-and-feature-flags)
- [Adding a module](#adding-a-module)
- [Module folders and sparse checkout](#module-folders-and-sparse-checkout)

## Quick start

Requirements: Xcode 16 or later, [XcodeGen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`).

```bash
git clone https://github.com/AhmedRagab99/AppModuleKitDemo.git
cd AppModuleKitDemo
xcodegen generate          # creates AppModuleKitDemo.xcodeproj from project.yml
open AppModuleKitDemo.xcodeproj
```

The app builds every module from its folder. To work on a few modules only, see
[Module folders and sparse checkout](#module-folders-and-sparse-checkout).

Run the **AppModuleKit** scheme on an iPhone simulator. To sign in, open **Account** from
the home screen and tap **Use the demo account** (`demo@appmodulekit.dev` / `password123`).

To start the app on a given screen, add a launch argument to the scheme:
`-openURL appmodulekit://ecommerce/product/p-101` (any link from
[Deep links](#deep-links-and-feature-flags)). From the command line:

```bash
xcrun simctl launch booted dev.appmodulekit.demo -openURL appmodulekit://cart
```

`xcrun simctl openurl booted appmodulekit://cart` works too, but iOS first asks
"Open in AppModuleKit?" and waits for a tap.

## Repository layout

```text
AppModuleKitDemo/                 ← this repo: the Application and every module
├── App/                          ← @main app: lists the modules and hands them to AppModule
├── project.yml                   ← XcodeGen spec (iOS target, links the module folders by path)
├── scripts/modules.sh            ← sparse checkout: pick the modules in your working tree
├── scripts/test-all.sh           ← tests every checked-out module on an iOS simulator
│                                   one folder per module, each its own Swift package:
├── ModuleKit/                    ← interfaces: provider protocols, registry, routing
├── CachingModule/                ← shared: memory/disk cache, preferences
├── NetworkingModule/             ← shared: API client, stub transport
├── NavigationModule/             ← shared: Router, navigation containers
├── LoginModule/                  ← feature (+ Runner/)
├── CartModule/                   ← feature
├── ECommerceModule/              ← feature (+ Runner/)
└── AppModule/                    ← the shell: startup, tabs, home, search, settings
```

Inside every feature module:

```text
Sources/<Module>/
├── <Module>.swift     ← public entry type: descriptor + makeProviders(resolver:)
├── Contract/          ← PUBLIC: the module's id, models, screens and the list of its operations
├── Domain/            ← use cases, services, repositories, and the models it decodes from
│                        other modules' responses (only the fields it reads)
├── Providers/         ← implementations of the ModuleKit provider protocols
└── UI/                ← SwiftUI screens (2–5 per module)
```

## The dependency rule

```text
                ┌───────────────── App target ─────────────────┐
                │ imports every feature module + AppModule      │
                └───────────────────────┬───────────────────────┘
                                        │ registers them
          ┌──────────────┬──────────────┼──────────────┐
        Login          Cart        ECommerce       AppModule
          └──────────────┴──────────────┼──────────────┘
                     each depends ONLY on ↓ (never on another feature module)
              ModuleKit · CachingModule · NetworkingModule · NavigationModule
```

- A feature module's `Package.swift` lists only ModuleKit and shared modules.
- ModuleKit has no dependencies and knows no feature module. It defines only one
  module id, `.application`.
- The App target is the only code that names every module.

## How modules share logic

ModuleKit has **one** logic protocol, with one function. It holds no module's operations
or models (`ModuleKit/Sources/ModuleKit/Contracts/LogicContract.swift`):

```swift
public protocol ModuleKitLogicContract: ModuleKitProvider {
    func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse
}

public struct ModuleKitLogicResponse: Codable, Sendable {   // { "module": ..., "responseModel": <JSON> }
    public let module: String
    public let responseModel: Data
    public func decode<Model: Decodable>(_ type: Model.Type) throws -> Model
}
```

### 1. The owner implements it

`CartModule/Sources/CartModule/Providers/CartLogic.swift` switches on the operation,
decodes its input from the JSON payload and returns its result as JSON:

```swift
struct CartLogic: ModuleKitLogicContract {
    func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse {
        switch operation {
        case "addToCart":
            let input = try ModuleKitJSON.decode(AddToCartInput.self, from: payload, context: "\(module).\(operation)")
            return try ModuleKitLogicResponse(module: module, model: await addToCart.addToCart(input.item))
        // removeItems, fetchCart, updateQuantity, clearCart, itemCount
        default:
            throw ModuleKitError.unknownOperation(module: module, operation: operation)
        }
    }
}
```

The owner lists its operations, their payload fields and their response models at the top
of its `Contract/` file.

### 2. A caller runs it by name and decodes its own model

```swift
// ECommerceModule, product screen: no `import CartModule` anywhere.
struct AddToCartModuleModel: Decodable { let message: String }   // only what the shop shows

let added = try await resolver
    .execute(module: "CartModule", operation: "addToCart", payload: ["item": item])
    .decode(AddToCartModuleModel.self)
```

What happens:

1. The resolver encodes the payload as JSON and finds the logic registered by `"CartModule"`.
2. Cart decodes the payload into its own types, runs the operation and encodes the result.
3. The caller decodes the JSON into its own model. Fields it leaves out are ignored; a field
   it declares must be in the JSON or be optional.
4. The resolver records a `.logic` analytics event (`ECommerceModule → CartModule.addToCart`).

There are no wrappers: each call site runs `resolver.execute` itself, and the models a
caller decodes live in its `Domain/` folder (for example
`ECommerceModule/Sources/ECommerceModule/Domain/CartItem.swift`).

The compiler does not check operation names or JSON fields across modules. When an owner
renames one, a caller fails when the call runs: the error names the module, the operation
and the missing field (`CartModule.updateQuantity: missing "quantity"`).

### Who calls whom

| Direction | Call | Where |
| --- | --- | --- |
| ECommerce → Cart | `addToCart { item }` | product screen "Add to cart" |
| ECommerce → Cart | `itemCount` | cart badge in the shop toolbar |
| Cart → ECommerce | `featuredProducts` | "Recommended from the shop" on the cart screen (`RecommendationsUseCase`) |
| Cart → ECommerce | `productDetails { productID }` | category and rating under each shop item in the cart (`ShopDetailsUseCase`), one call per item, run together |
| Cart → AppModule | `appInfo` | "About this app" on the cart screen: app name, version and build (`AppInfoUseCase`) |
| Cart, ECommerce, AppModule → Login | `currentSession`, `isAuthenticated`, `currentUser`, `accessToken`, `signOut` | sessions, delivery address, API tokens |

The cart screen, titled **Cart · CartModule**, labels each section with the module its data
came from: "added by ECommerceModule" on the shop's items, "from CartModule" on the summary,
"from ECommerceModule" on the recommendations and "from AppModule" on the app's name and
build. Cart takes these names from the `module` field of each logic response, so a label
always names the module that answered (`CartModule/Sources/CartModule/Domain/FromModule.swift`).

### In the code: what Cart gets from AppModule and ECommerce

These are the real functions behind the cart screen's shop and app data. All three are in
`CartModule/Sources/CartModule/Domain/CartUseCases.swift`, and none of them imports
another module:

| Function in CartModule | Runs | Answered by | Shown on the cart screen |
| --- | --- | --- | --- |
| `RecommendationsUseCase.recommendations(limit:)` | `ECommerceModule` · `featuredProducts` | `ECommerceLogic` | "Recommended" section |
| `ShopDetailsUseCase.details(for:)` | `ECommerceModule` · `productDetails { productID }` | `ECommerceLogic` | category and rating under each shop item |
| `AppInfoUseCase.appInfo()` | `AppModule` · `appInfo` | `AppLogic` | "About this app": name, version, build |

**From ECommerce: featured products** (`RecommendationsUseCase`)

```swift
func recommendations(limit: Int = 3) async -> FromModule<[ECommerceProductModel]>? {
    guard let featured = try? await resolver.execute(module: "ECommerceModule", operation: "featuredProducts")
        .decodeFromModule([ECommerceProductModel].self) else { return nil }
    let inCart = Set(await repository.summary().items.map(\.id))
    return FromModule(module: featured.module, model: Array(featured.model.filter { !inCart.contains($0.id) }.prefix(limit)))
}
```

**From ECommerce: product details, one call per shop item, run together** (`ShopDetailsUseCase`)

```swift
func details(for items: [CartItemModel]) async -> FromModule<[String: ECommerceProductModel]>? {
    let productIDs = Set(items.filter { $0.source == .eCommerce }.map(\.id))
    let resolver = resolver
    return await withTaskGroup(of: FromModule<ECommerceProductModel>?.self) { group in
        for productID in productIDs {
            group.addTask {
                try? await resolver.execute(module: "ECommerceModule", operation: "productDetails", payload: ["productID": productID])
                    .decodeFromModule(ECommerceProductModel.self)
            }
        }
        var module: String?
        var details: [String: ECommerceProductModel] = [:]
        for await answer in group {
            guard let answer else { continue }
            module = answer.module
            details[answer.model.id] = answer.model
        }
        return module.map { FromModule(module: $0, model: details) }
    }
}
```

**From AppModule: the app's name and build** (`AppInfoUseCase`)

```swift
func appInfo() async -> FromModule<AppInfoModel>? {
    try? await resolver.execute(module: "AppModule", operation: "appInfo").decodeFromModule(AppInfoModel.self)
}
```

Each answer is decoded into Cart's own models, which keep only the fields the cart shows
(`Domain/ShopProduct.swift`, `Domain/AppInfo.swift`):

```swift
struct ECommerceProductModel: ModuleKitModel, Hashable, Identifiable {
    let id: String
    let name: String
    let brand: String
    let category: String
    let price: Decimal
    let rating: Double
    let systemImage: String
}

struct AppInfoModel: ModuleKitModel, Hashable {
    let appName: String
    let version: String
    let build: String
}
```

`decodeFromModule` keeps the answering module next to the model (`Domain/FromModule.swift`):

```swift
extension ModuleKitLogicResponse {
    func decodeFromModule<Model: Decodable & Sendable>(_ type: Model.Type) throws -> FromModule<Model> {
        FromModule(module: module, model: try decode(Model.self))
    }
}
```

The cart's view model runs the three calls together each time the screen appears
(`UI/CartView.swift`):

```swift
func reload() async {
    cart = await dependencies.fetchCart.fetchCart()
    isLoading = false

    // Other modules' logic, run by name through ModuleKit, all at once.
    let dependencies = dependencies
    let items = cart.items
    async let recommendations = dependencies.recommendations.recommendations()
    async let shopDetails = dependencies.shopDetails.details(for: items)
    async let appInfo = appInfo == nil ? dependencies.appInfo.appInfo() : appInfo
    self.recommendations = await recommendations
    self.shopDetails = await shopDetails
    self.appInfo = await appInfo
}
```

On the other side, each owner answers in its one `execute`. ECommerce
(`ECommerceModule/Sources/ECommerceModule/Providers/ECommerceProviders.swift`):

```swift
case .featuredProducts:
    model = try await dependencies.catalog.featured()
case .productDetails:
    let input = try ModuleKitJSON.decode(ProductDetailsInput.self, from: payload, context: context)
    model = try await dependencies.catalog.product(id: input.productID)
```

AppModule (`AppModule/Sources/AppModule/Providers/AppProviders.swift`):

```swift
case "appInfo":
    let info = Bundle.main.infoDictionary ?? [:]
    return try ModuleKitLogicResponse(module: module, model: AppInfoModel(
        appName: info["CFBundleDisplayName"] as? String ?? info["CFBundleName"] as? String ?? "AppModuleKit",
        version: info["CFBundleShortVersionString"] as? String ?? "1.0",
        build: info["CFBundleVersion"] as? String ?? "1",
        registeredModules: dependencies.resolver.registeredModules.map(\.id.rawValue)
    ))
```

Nothing else crosses modules. A module never opens another module's screen, and there are
no events: a screen reads what it shows with `execute` each time it appears. The shell
(AppModule) is the one place that shows every module's screens, generically: tabs, the
home launcher, widgets, search results and deep links.

## Registering modules

Every module exposes one entry type that conforms to `ModuleKitModule`:

```swift
public enum CartModule: ModuleKitModule {
    public static let descriptor = ModuleDescriptor(id: .cart, displayName: "Cart", ...,
                                                    featureFlags: [.cartExpressCheckout])
    public static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider] {
        [CartLogic(...), CartModulePresentationProvider(...), ...]
    }
}
```

The App target lists the modules in its `init` and hands them to AppModule
(`App/AppModuleKitDemoApp.swift`):

```swift
init() {
    let bootstrap = AppModuleBootstrap(modules: [
        LoginModule.self, CartModule.self, ECommerceModule.self,
    ])
    _bootstrap = StateObject(wrappedValue: bootstrap)
}
```

`AppModuleBootstrap` (`AppModule/Sources/AppModule/Startup/`) runs the startup:

1. It creates the `ModuleRegistry` and registers the Application's own providers
   (`ConsoleAnalyticsProvider`).
2. It calls `registry.registerModule(module)` for each module. Each module builds its
   providers with a resolver scoped to itself, and the registry checks that each screen
   enum names the registering module as its owner and that a module registers at most one
   logic contract.
3. It registers AppModule, the shell, and shows `AppModulePresentations.root`.

Registration order does not matter. Modules keep their resolver and look the other
modules up when they call them, so cycles like Cart ⇄ ECommerce are fine.

## ModuleKit protocols

| Protocol | What it is for | Example |
| --- | --- | --- |
| `ModuleKitLogicContract` | business operations other modules run by name, with JSON in and out | `execute(module: "CartModule", operation: "addToCart", payload:)` |
| `PresentationProviderApis` + `ModuleKitPresentationProvider` | the module's own screens, shown by hosts | `ECommerceModulePresentations.productDetail` |
| `ModuleKitAnalyticsProvider` | analytics destinations (fan-out) | console log, AppModule's activity feed |
| `ModuleKitDeepLinkProvider` | the module's slice of `appmodulekit://` | `appmodulekit://ecommerce/product/p-101` |
| `ModuleKitFeatureFlagProvider` / `ModuleKitMutableFeatureFlagProvider` | flag values and overrides | AppModule's settings toggles |
| `ModuleKitWidgetProvider` | cards on the home dashboard | cart total, featured products |
| `ModuleKitSearchProvider` | results in the global search | products |
| `ModuleKitRegistry` / `ModuleKitResolver` | caller side / module side of the registry | `registerModule`, `resolver.execute(...)` |

## The modules

| Module | Screens | Owns | Uses |
| --- | --- | --- | --- |
| **LoginModule** | account, sign in, sign up, forgot password | session, user, token, sign in/up/out | — |
| **CartModule** | cart (with shop details and recommendations, and the app's name and build), item editor, checkout review | `addToCart`, `removeItems`, `fetchCart`, ... | Login logic, ECommerce logic, AppModule's `appInfo` |
| **ECommerceModule** | catalog, product detail, search, wishlist | products, search | Login logic, Cart logic |
| **AppModule** | home, search, activity, settings, module catalog | startup (`AppModuleBootstrap`), the shell | Login logic, Cart item count |

Checkout in CartModule places the order for a signed-in user: the cart is emptied and its
total shown. A signed-out user is asked to sign in on the Account screen first; checkout
and the wishlist never open Login's screens themselves.

Shared modules: **CachingModule** (actor-based memory and disk caches, preferences),
**NetworkingModule** (`APIClient` with interceptors and a `StubTransport` serving each
module's demo backend) and **NavigationModule** (`Router` with `push(screen:)`, deep links
and sheets).

## SPM runners

LoginModule and ECommerceModule each have a `Runner/` folder: a small iOS app that runs the
module on its own.

```bash
cd ECommerceModule/Runner && xcodegen generate && open ECommerceModuleRunner.xcodeproj
```

- **ECommerceModuleRunner** registers ECommerceModule with mocks of Login and Cart
  (`Runner/Sources/Mocks/`). The mocks are registered under the real ids, `"LoginModule"`
  and `"CartModule"`, and answer the same operation names with the same JSON fields. Its
  Runner tab signs the mock shopper in and out and empties the mock cart.
- **LoginModuleRunner** registers the real LoginModule and a mock consumer module that
  runs each Login operation, showing the JSON it gets back.

## Deep links and feature flags

**Deep links** (`appmodulekit://`, handled by each module's deep link provider):

| Module | Links |
| --- | --- |
| AppModule | `app/search`, `app/activity`, `app/settings`, `app/modules` |
| Login | `login/account`, `login/sign-in` |
| Cart | `cart`, `cart/checkout` |
| ECommerce | `ecommerce`, `ecommerce/product/p-101`, `ecommerce/search`, `ecommerce/wishlist` |

**Feature flags** are declared by their owner in `ModuleDescriptor.featureFlags`. AppModule's
settings list every registered module's flags and can override them: `cart.expressCheckout`,
`eCommerce.wishlist`.

## Adding a module

1. Create a package that depends only on ModuleKit and the shared modules, by path
   (`.package(path: "../ModuleKit")`), with `platforms: [.iOS(.v16)]`.
2. Declare its contract in `Sources/<Module>/Contract/`: a `ModuleIdentifier` constant, its
   models, the list of its logic operations (payload → response model), and its screen enum.
3. Implement `ModuleKitLogicContract` (one `execute` that switches on the operation), the
   other providers and a `ModuleKitModule` entry type.
4. To use another module, call `resolver.execute(module:operation:payload:)` and decode the
   response into a model in your `Domain/` folder that holds only the fields you read.
5. Add its folder at the top of the repository, next to the other modules.
6. Add it to `project.yml` (`packages` with `path: NewModule`, and the target's
   `dependencies`), to the module lists in `scripts/modules.sh` and `scripts/test-all.sh`,
   and to the module list in `App/AppModuleKitDemoApp.swift`.

## Module folders and sparse checkout

Every module is a folder at the top of `main`, and each folder is its own Swift package
(`CartModule/Package.swift`). Modules depend on their siblings by path
(`.package(path: "../ModuleKit")`), and the app's `project.yml` links them the same way
(`path: CartModule`). There is one history: a change that touches ModuleKit and CartModule is
one commit, reviewed and reverted together.

### Check out only the modules you work on

Git's sparse checkout keeps the repository whole but puts only the folders you choose in your
working tree. `scripts/modules.sh` picks the folders for you, adding the sibling modules
each one depends on (read from its `Package.swift`):

```bash
scripts/modules.sh use CartModule     # CartModule + ModuleKit, CachingModule, NavigationModule
scripts/modules.sh add LoginModule    # add LoginModule (and what it needs)
scripts/modules.sh list               # which modules are checked out
scripts/modules.sh app                # App/ and every module, to build the app
scripts/modules.sh all                # sparse checkout off: everything
```

To avoid downloading the other modules at all, clone without file contents and with only the
top-level files, then pick your modules. Git fetches files only for the folders you check
out:

```bash
git clone --filter=blob:none --sparse https://github.com/AhmedRagab99/AppModuleKitDemo.git
cd AppModuleKitDemo
git sparse-checkout add scripts        # gets scripts/modules.sh
scripts/modules.sh use CartModule
```

Commit, pull and push as usual: the folders you didn't check out stay in the repository
untouched, and `git pull` updates only the ones you have.

### Tests

The modules are iOS-only, so their tests run on an iOS simulator. `scripts/test-all.sh`
runs `xcodebuild test` for every module that is checked out and skips the rest
(`scripts/test-all.sh CartModule` for one; set `SIMULATOR="iPhone 17"` to pick a device).
