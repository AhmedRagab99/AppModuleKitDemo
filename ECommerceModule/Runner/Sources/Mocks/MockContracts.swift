import Foundation
import ModuleKit

// The models the mocks answer with. The runner does not depend on LoginModule or CartModule,
// so, like any module, it declares the models it needs. The mocks answer the same operation
// names with the same JSON fields as the real modules.

extension ModuleIdentifier {
    static let login: ModuleIdentifier = "LoginModule"
    static let cart: ModuleIdentifier = "CartModule"
}

// MARK: - Login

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

// MARK: - Cart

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

// MARK: - Calls the Runner tab makes

extension ModuleKitResolver {
    func currentSession() async -> LoginSessionModel {
        (try? await execute(module: ModuleIdentifier.login.rawValue, operation: "currentSession").decode(LoginSessionModel.self)) ?? .signedOut
    }

    func signIn() async {
        _ = try? await execute(module: ModuleIdentifier.login.rawValue, operation: "signIn")
    }

    func signOut() async {
        _ = try? await execute(module: ModuleIdentifier.login.rawValue, operation: "signOut")
    }

    func cartItemCount() async -> Int {
        (try? await execute(module: ModuleIdentifier.cart.rawValue, operation: "itemCount").decode(Int.self)) ?? 0
    }

    func clearCart() async {
        _ = try? await execute(module: ModuleIdentifier.cart.rawValue, operation: "clearCart")
    }
}
