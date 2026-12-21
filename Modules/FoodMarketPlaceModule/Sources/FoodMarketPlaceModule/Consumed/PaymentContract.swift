import ModuleKit

// FoodMarketPlaceModule's mirror of PaymentModule's contract (PaymentModule/Sources/
// PaymentModule/Contract/PaymentContract.swift). Food only listens: when a payment
// includes food, it places the order.

extension ModuleKitEvent.Name {
    /// payload: `receiptID`, `reference`, `amount`, `sources` (comma separated module ids).
    static let paymentDidComplete: Self = "payment.didComplete"
}
