import Foundation
import ModuleKit

/// Extras offered on the payment page. They are added to the cart through CartModule's
/// logic, which is the spec's example of one module running another module's code.
struct PaymentAddOn: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let price: Decimal
    let systemImage: String

    static let all = [
        PaymentAddOn(id: "addon-gift-wrap", title: "Gift wrap", subtitle: "Wrapped with a handwritten card", price: Decimal(string: "4.99")!, systemImage: "gift"),
        PaymentAddOn(id: "addon-protection", title: "Purchase protection", subtitle: "Covers damage for 12 months", price: Decimal(string: "2.99")!, systemImage: "shield.checkered"),
        PaymentAddOn(id: "addon-round-up", title: "Round up for charity", subtitle: "Donate $1 to local food banks", price: 1, systemImage: "heart"),
    ]

    var cartItem: CartItemModel {
        CartItemModel(id: id, source: .payment, title: title, subtitle: subtitle, unitPrice: price, systemImage: systemImage)
    }
}

@MainActor
final class PaymentPageViewModel: ObservableObject {
    enum Mode: Equatable {
        /// Pays the cart (checkout journey).
        case cart
        /// Pays a fixed amount (direct payment journey, e.g. a telecom plan).
        case direct(amount: Decimal, reference: String, summary: String)
    }

    @Published private(set) var cart: CartSummaryModel?
    @Published private(set) var methods: [PaymentMethodModel] = []
    @Published var selectedMethodID: String?
    @Published private(set) var payer: LoginUserModel?
    @Published private(set) var addedAddOnIDs: Set<String> = []
    @Published private(set) var isLoading = true
    @Published private(set) var isPaying = false
    @Published var errorMessage: String?

    let mode: Mode
    let dependencies: PaymentDependencies

    init(dependencies: PaymentDependencies, mode: Mode) {
        self.dependencies = dependencies
        self.mode = mode
    }

    var resolver: any ModuleKitResolver { dependencies.resolver }

    private var cartLogic: ModuleKitLogicClient<CartModuleLogicProviders> {
        resolver.logic(CartModuleLogicProviders.self)
    }

    var amount: Decimal {
        switch mode {
        case .cart: cart?.total ?? 0
        case .direct(let amount, _, _): amount
        }
    }

    var summary: String {
        switch mode {
        case .cart:
            guard let cart, !cart.isEmpty else { return "Your cart is empty" }
            return "Cart · \(cart.itemCount) items"
        case .direct(_, _, let summary):
            return summary
        }
    }

    var canPay: Bool { amount > 0 && selectedMethodID != nil && !isPaying }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        // Login logic: show who pays.
        payer = try? await resolver.login.currentUser()
        methods = await dependencies.service.methods(includeApplePay: resolver.isEnabled(.paymentApplePay))
        if selectedMethodID == nil || !methods.contains(where: { $0.id == selectedMethodID }) {
            selectedMethodID = methods.first(where: \.isDefault)?.id ?? methods.first?.id
        }
        if mode == .cart {
            await reloadCart()
        }
    }

    /// Executes CartModule's `addToCart` from the payment page without importing CartModule.
    func add(_ addOn: PaymentAddOn) async {
        do {
            let added: AddToCartModuleModel = try await cartLogic.execute(
                .addToCart,
                using: [CartModuleLogicProviders.DataKeys.item: addOn.cartItem]
            )
            cart = added.cart
            addedAddOnIDs.insert(addOn.id)
            resolver.track("payment.addOnAdded", parameters: ["addOn": addOn.id])
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Undo for an add-on: CartModule's `removeItems`.
    func remove(_ addOn: PaymentAddOn) async {
        do {
            _ = try await cartLogic.execute(for: [.removeItems], using: [CartModuleLogicProviders.DataKeys.itemIDs: [addOn.id]])
            addedAddOnIDs.remove(addOn.id)
            await reloadCart()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func pay() async -> PaymentReceiptModel? {
        isPaying = true
        errorMessage = nil
        defer { isPaying = false }
        do {
            let receipt: PaymentReceiptModel
            switch mode {
            case .cart:
                let sources = cart?.sources ?? []
                receipt = try await dependencies.makePayment.makePayment(amount: amount, reference: "cart", summary: summary, methodID: selectedMethodID, sources: sources)
                // The cart is paid: empty it through CartModule's logic.
                _ = try? await cartLogic.execute(.clearCart, as: CartSummaryModel.self)
            case let .direct(amount, reference, summary):
                receipt = try await dependencies.makePayment.makePayment(amount: amount, reference: reference, summary: summary, methodID: selectedMethodID, sources: [])
            }
            return receipt
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    private func reloadCart() async {
        do {
            cart = try await cartLogic.execute(.fetchCart, as: CartSummaryModel.self)
            addedAddOnIDs = Set(cart?.items.filter { $0.source == .payment }.map(\.id) ?? [])
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
