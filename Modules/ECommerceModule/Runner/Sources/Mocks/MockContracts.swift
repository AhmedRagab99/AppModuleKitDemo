import Foundation
import ModuleKit

// The runner's copies of the LoginModule and CartModule contracts: what the mocks
// implement. The runner does not depend on LoginModule or CartModule, so, like any
// module, it declares the parts it needs with the owners' module ids, API names and data
// keys. The Runner tab checks them against ECommerceModule's own mirrors
// (`resolver.verifyContracts(usedBy: ECommerceModule.self)`).

extension ModuleIdentifier {
    static let login: ModuleIdentifier = "LoginModule"
    static let cart: ModuleIdentifier = "CartModule"
}

// MARK: - Login

enum LoginModuleLogicProviders: String, LogicProviderApis {
    case currentSession
    case isAuthenticated
    case currentUser
    case accessToken
    case signIn
    case signOut

    static let moduleIdentifier: ModuleIdentifier = .login

    var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .currentSession, .signIn: LoginSessionModel.self
        case .isAuthenticated, .signOut: Bool.self
        case .currentUser: LoginUserModel.self
        case .accessToken: String.self
        }
    }
}

struct LoginUserModel: ModuleKitModel, Hashable {
    let id: String
    let fullName: String
    let email: String
    let phoneNumber: String
    let deliveryAddress: String
    let memberSince: Date
}

struct LoginSessionModel: ModuleKitModel, Hashable {
    let user: LoginUserModel?
    let accessToken: String?
    let expiresAt: Date?

    var isAuthenticated: Bool {
        guard user != nil, accessToken != nil else { return false }
        return expiresAt.map { $0 > Date() } ?? true
    }

    static let signedOut = LoginSessionModel(user: nil, accessToken: nil, expiresAt: nil)
}

enum LoginModuleJourneys: String, JourneyProviderApis {
    case signIn

    static let moduleIdentifier: ModuleIdentifier = .login

    enum DataKeys {
        static let reason = "login.journey.reason"
    }
}

extension ModuleKitEvent.Name {
    static let sessionDidChange: Self = "login.sessionDidChange"
    static let cartDidChange: Self = "cart.didChange"
}

extension ModuleKitResolver {
    var login: ModuleKitLogicClient<LoginModuleLogicProviders> {
        logic(LoginModuleLogicProviders.self)
    }
}

extension ModuleKitLogicClient where Api == LoginModuleLogicProviders {
    func currentSession() async -> LoginSessionModel {
        (try? await execute(.currentSession, as: LoginSessionModel.self)) ?? .signedOut
    }
}

// MARK: - Cart

enum CartModuleLogicProviders: String, LogicProviderApis {
    case addToCart
    case removeItems
    case fetchCart
    case updateQuantity
    case clearCart
    case itemCount

    static let moduleIdentifier: ModuleIdentifier = .cart

    var moduleProvidersApisTypes: any ModuleKitModel.Type {
        switch self {
        case .addToCart: AddToCartModuleModel.self
        case .removeItems: String.self
        case .fetchCart, .updateQuantity, .clearCart: CartSummaryModel.self
        case .itemCount: Int.self
        }
    }

    var requiredAdditionalDataKeys: [String] {
        switch self {
        case .addToCart: [DataKeys.item]
        case .removeItems: [DataKeys.itemIDs]
        case .updateQuantity: [DataKeys.itemID, DataKeys.quantity]
        default: []
        }
    }

    var additionalDataTypes: [String: any ModuleKitModel.Type] {
        switch self {
        case .addToCart: [DataKeys.item: CartItemModel.self]
        case .removeItems: [DataKeys.itemIDs: [String].self]
        case .updateQuantity: [DataKeys.itemID: String.self, DataKeys.quantity: Int.self]
        default: [:]
        }
    }

    enum DataKeys {
        static let item = "cart.item"
        static let itemIDs = "cart.itemIDs"
        static let itemID = "cart.itemID"
        static let quantity = "cart.quantity"
    }
}

struct CartItemModel: ModuleKitModel, Hashable {
    let id: String
    let source: ModuleIdentifier
    var title: String
    var subtitle: String
    var unitPrice: Decimal
    var quantity: Int
    var systemImage: String

    var lineTotal: Decimal { unitPrice * Decimal(quantity) }
}

struct CartSummaryModel: ModuleKitModel, Hashable {
    var items: [CartItemModel]
    var currencyCode: String
    var total: Decimal

    var itemCount: Int { items.reduce(0) { $0 + $1.quantity } }
    var isEmpty: Bool { items.isEmpty }

    static let empty = CartSummaryModel(items: [], currencyCode: "USD", total: 0)
}

struct AddToCartModuleModel: ModuleKitModel, Hashable {
    let addedItem: CartItemModel
    let cart: CartSummaryModel
    let message: String
}

enum CartModulePresentations: String, PresentationProviderApis {
    case cart

    static let moduleIdentifier: ModuleIdentifier = .cart
}
