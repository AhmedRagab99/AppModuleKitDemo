import ModuleKit
import SwiftUI

extension Decimal {
    func money(_ currencyCode: String = "USD") -> String {
        formatted(.currency(code: currencyCode))
    }
}

struct PaymentMethodRow: View {
    let method: PaymentMethodModel
    var isSelected = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: method.systemImage)
                .foregroundStyle(.green)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(method.title)
                    if method.isDefault {
                        Text("Default")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.green.opacity(0.15)))
                    }
                }
                Text(method.detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if isSelected {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
        }
        .contentShape(Rectangle())
    }
}

struct ReceiptRow: View {
    let receipt: PaymentReceiptModel

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(receipt.summary)
                Text("\(receipt.date.formatted(date: .abbreviated, time: .shortened)) · \(receipt.methodTitle)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(receipt.amount.money(receipt.currencyCode)).monospacedDigit()
        }
    }
}
