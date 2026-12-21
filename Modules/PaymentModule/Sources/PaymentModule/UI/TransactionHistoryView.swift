import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 4: every receipt, newest first.
struct TransactionHistoryView: View {
    @EnvironmentObject private var router: Router
    @State private var receipts: [PaymentReceiptModel] = []

    let dependencies: PaymentDependencies

    var body: some View {
        List {
            if receipts.isEmpty {
                Text("No payments yet. Check out a cart or top up your phone line.")
                    .foregroundStyle(.secondary)
            }
            ForEach(receipts) { receipt in
                Button {
                    router.push(PaymentRoute.receipt(receipt, finishesJourney: false))
                } label: {
                    ReceiptRow(receipt: receipt)
                }
                .buttonStyle(.plain)
            }
        }
        .moduleInlineNavigationTitle("Transactions")
        .navigationDestination(for: PaymentRoute.self) { route in
            if case .receipt(let receipt, _) = route {
                PaymentResultView(receipt: receipt, moduleName: { dependencies.resolver.descriptor(for: $0)?.displayName ?? $0.rawValue }, onDone: nil)
            }
        }
        .task {
            dependencies.resolver.trackScreen("Payment.TransactionHistory")
            receipts = await dependencies.service.receipts()
        }
    }
}

/// Screen 5: a receipt. Ends the journey when shown after a payment.
struct PaymentResultView: View {
    let receipt: PaymentReceiptModel
    let moduleName: (ModuleIdentifier) -> String
    let onDone: (@MainActor () -> Void)?

    var body: some View {
        Form {
            Section {
                VStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 56)).foregroundStyle(.green)
                    Text(receipt.amount.money(receipt.currencyCode))
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                    Text(onDone == nil ? receipt.summary : "Payment successful").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            Section("Receipt") {
                LabeledContent("Receipt", value: receipt.id)
                LabeledContent("Paid with", value: receipt.methodTitle)
                LabeledContent("Payer", value: receipt.payerName)
                LabeledContent("Date", value: receipt.date.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("Reference", value: receipt.reference)
                if !receipt.sources.isEmpty {
                    LabeledContent("Items from", value: receipt.sources.map(moduleName).joined(separator: ", "))
                }
            }
            if let onDone {
                Section {
                    Button {
                        onDone()
                    } label: {
                        Text("Done").bold().frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .moduleInlineNavigationTitle("Receipt")
        .navigationBarBackButtonHiddenIfNeeded(onDone != nil)
    }
}

private extension View {
    @ViewBuilder
    func navigationBarBackButtonHiddenIfNeeded(_ hidden: Bool) -> some View {
        navigationBarBackButtonHidden(hidden)
    }
}
