import ModuleKit
import NavigationModule
import SwiftUI

/// Home dashboard card supplied through `ModuleKitWidgetProvider`.
struct PaymentWidgetView: View {
    @EnvironmentObject private var router: Router
    @State private var latest: PaymentReceiptModel?

    let dependencies: PaymentDependencies

    var body: some View {
        Button {
            router.push(screen: PaymentModulePresentations.transactionHistory)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "creditcard.fill").font(.title2).foregroundStyle(.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Last payment").font(.headline)
                    Text(latest.map { "\($0.summary) · \($0.date.formatted(date: .abbreviated, time: .omitted))" } ?? "No payments yet")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                if let latest {
                    Text(latest.amount.money(latest.currencyCode)).font(.headline.monospacedDigit())
                }
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 18).fill(Color.green.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .task {
            latest = await dependencies.service.receipts().first
            for await _ in dependencies.resolver.events(.paymentDidComplete) {
                latest = await dependencies.service.receipts().first
            }
        }
    }
}
