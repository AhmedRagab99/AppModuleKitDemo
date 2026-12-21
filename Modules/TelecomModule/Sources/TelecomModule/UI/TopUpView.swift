import Charts
import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 4: top up credit. Charges through PaymentModule's *logic* (no payment UI).
struct TopUpView: View {
    @State private var amount: Decimal = 20
    @State private var balance: TelecomBalanceModel?
    @State private var message: String?
    @State private var errorMessage: String?
    @State private var isWorking = false

    let dependencies: TelecomDependencies

    private let amounts: [Decimal] = [10, 20, 50]

    var body: some View {
        Form {
            if let balance {
                Section {
                    LabeledContent("Current credit", value: balance.credit.money(balance.currencyCode))
                }
            }
            Section("Amount") {
                Picker("Amount", selection: $amount) {
                    ForEach(amounts, id: \.self) { Text($0.money()).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            if let message {
                Section { Label(message, systemImage: "checkmark.circle.fill").foregroundStyle(.green) }
            }
            if let errorMessage {
                Section { Label(errorMessage, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red) }
            }
            Section {
                Button {
                    Task { await topUp() }
                } label: {
                    HStack {
                        Spacer()
                        if isWorking { ProgressView() } else { Text("Top up \(amount.money())").bold() }
                        Spacer()
                    }
                }
                .disabled(isWorking)
            } footer: {
                Text("Charged to your default payment method with PaymentModuleLogicProviders.makePayment.")
            }
        }
        .formStyle(.grouped)
        .moduleInlineNavigationTitle("Top up")
        .task {
            dependencies.resolver.trackScreen("Telecom.TopUp")
            balance = try? await dependencies.useCases.lineBalance()
        }
    }

    private func topUp() async {
        isWorking = true
        message = nil
        errorMessage = nil
        defer { isWorking = false }
        do {
            balance = try await dependencies.useCases.topUp(amount: amount)
            message = "Added \(amount.money()). New credit: \(balance?.credit.money() ?? "")."
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Screen 5: usage insights (behind the telecom.usageInsights flag).
struct UsageView: View {
    @State private var usage: [(day: Date, gigabytes: Double)] = []

    let dependencies: TelecomDependencies

    var body: some View {
        List {
            if !dependencies.resolver.isEnabled(.telecomUsageInsights) {
                Text("Usage insights are turned off by the telecom.usageInsights feature flag.").foregroundStyle(.secondary)
            } else {
                Section("Data used, last 7 days") {
                    Chart(usage, id: \.day) { entry in
                        BarMark(
                            x: .value("Day", entry.day, unit: .day),
                            y: .value("GB", entry.gigabytes)
                        )
                        .foregroundStyle(.blue.gradient)
                    }
                    .frame(height: 220)
                    .padding(.vertical, 8)
                }
                Section {
                    LabeledContent("Total", value: "\(usage.reduce(0) { $0 + $1.gigabytes }.formatted(.number.precision(.fractionLength(1)))) GB")
                    LabeledContent("Daily average", value: "\((usage.reduce(0) { $0 + $1.gigabytes } / Double(max(usage.count, 1))).formatted(.number.precision(.fractionLength(2)))) GB")
                }
            }
        }
        .moduleInlineNavigationTitle("Usage")
        .task {
            dependencies.resolver.trackScreen("Telecom.Usage")
            if let phone = try? await dependencies.useCases.phoneNumber() {
                usage = await dependencies.service.dailyUsage(for: phone)
            }
        }
    }
}

/// Home dashboard card: data and credit of the line.
struct TelecomWidgetView: View {
    @EnvironmentObject private var router: Router
    @State private var balance: TelecomBalanceModel?

    let dependencies: TelecomDependencies

    var body: some View {
        Button {
            router.push(screen: TelecomModulePresentations.dashboard)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "antenna.radiowaves.left.and.right").font(.title2).foregroundStyle(.blue)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Mobile").font(.headline)
                    Text(balance.map { "\($0.dataDescription) · \($0.minutesRemaining) min" } ?? "Sign in to see your line")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if let balance {
                    Text(balance.credit.money(balance.currencyCode)).font(.headline.monospacedDigit())
                }
                Image(systemName: "chevron.right").foregroundStyle(.tertiary)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 18).fill(Color.blue.opacity(0.1)))
        }
        .buttonStyle(.plain)
        .task {
            balance = try? await dependencies.useCases.lineBalance()
            for await _ in dependencies.resolver.events(.sessionDidChange, .paymentDidComplete) {
                try? await Task.sleep(for: .milliseconds(150))
                balance = try? await dependencies.useCases.lineBalance()
            }
        }
    }
}
