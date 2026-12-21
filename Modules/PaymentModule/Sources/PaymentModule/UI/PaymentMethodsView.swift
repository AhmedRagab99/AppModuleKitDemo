import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 2 (entry screen): saved payment methods and recent transactions.
struct PaymentMethodsView: View {
    @EnvironmentObject private var router: Router
    @State private var methods: [PaymentMethodModel] = []
    @State private var receipts: [PaymentReceiptModel] = []

    let dependencies: PaymentDependencies

    var body: some View {
        List {
            Section {
                ForEach(methods) { method in
                    PaymentMethodRow(method: method)
                        .swipeActions {
                            if !method.isDefault {
                                Button("Make default") {
                                    Task {
                                        await dependencies.service.setDefault(methodID: method.id)
                                        await reload()
                                    }
                                }
                                .tint(.green)
                            }
                        }
                }
                Button {
                    router.push(screen: PaymentModulePresentations.addCard)
                } label: {
                    Label("Add a card", systemImage: "plus.circle")
                }
            } header: {
                Text("Payment methods")
            } footer: {
                if !dependencies.resolver.isEnabled(.paymentApplePay) {
                    Text("Apple Pay is turned off by the payment.applePay feature flag.")
                }
            }

            Section("Recent transactions") {
                if receipts.isEmpty {
                    Text("No payments yet.").foregroundStyle(.secondary)
                } else {
                    ForEach(receipts.prefix(3)) { receipt in
                        Button {
                            router.push(PaymentRoute.receipt(receipt, finishesJourney: false))
                        } label: {
                            ReceiptRow(receipt: receipt)
                        }
                        .buttonStyle(.plain)
                    }
                    Button("See all transactions") {
                        router.push(screen: PaymentModulePresentations.transactionHistory)
                    }
                }
            }
        }
        .moduleNavigationTitle("Payments")
        .navigationDestination(for: PaymentRoute.self) { route in
            switch route {
            case .receipt(let receipt, _):
                PaymentResultView(receipt: receipt, moduleName: moduleName, onDone: nil)
            case .addCard:
                AddCardView(dependencies: dependencies)
            }
        }
        .task {
            dependencies.resolver.trackScreen("Payment.Methods")
            for await _ in dependencies.resolver.events(.paymentDidComplete, .featureFlagsDidChange) {
                await reload()
            }
        }
        .onAppear { Task { await reload() } }
    }

    private func moduleName(_ module: ModuleIdentifier) -> String {
        dependencies.resolver.descriptor(for: module)?.displayName ?? module.rawValue
    }

    private func reload() async {
        methods = await dependencies.service.methods(includeApplePay: dependencies.resolver.isEnabled(.paymentApplePay))
        receipts = await dependencies.service.receipts()
    }
}
