import ModuleKit
import NavigationModule
import SwiftUI

enum PaymentRoute: Hashable {
    case receipt(PaymentReceiptModel, finishesJourney: Bool)
    case addCard
}

/// Screen 1: the payment page (checkout and direct-payment journeys).
struct PaymentPageView: View {
    @EnvironmentObject private var router: Router
    @StateObject private var model: PaymentPageViewModel
    @State private var paidReceipt: PaymentReceiptModel?

    private let onFinish: @MainActor (ModuleKitJourneyOutcome) -> Void

    init(dependencies: PaymentDependencies, mode: PaymentPageViewModel.Mode, onFinish: @escaping @MainActor (ModuleKitJourneyOutcome) -> Void) {
        _model = StateObject(wrappedValue: PaymentPageViewModel(dependencies: dependencies, mode: mode))
        self.onFinish = onFinish
    }

    var body: some View {
        Form {
            Section {
                VStack(spacing: 6) {
                    Text(model.amount.money())
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(model.summary).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }

            if model.mode == .cart, let cart = model.cart, !cart.isEmpty {
                addOnsSection
            }

            Section("Pay with") {
                ForEach(model.methods) { method in
                    Button {
                        model.selectedMethodID = method.id
                    } label: {
                        PaymentMethodRow(method: method, isSelected: model.selectedMethodID == method.id)
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    router.push(PaymentRoute.addCard)
                } label: {
                    Label("Add a card", systemImage: "plus.circle")
                }
            }

            Section("Payer") {
                if let payer = model.payer {
                    LabeledContent(payer.fullName, value: payer.email)
                } else {
                    Button {
                        Task { await signIn() }
                    } label: {
                        Label("Sign in to pay", systemImage: "person.crop.circle.badge.exclamationmark")
                    }
                }
            }

            if let error = model.errorMessage {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                }
            }

            Section {
                Button {
                    Task { await pay() }
                } label: {
                    HStack {
                        Spacer()
                        if model.isPaying { ProgressView() } else { Text("Pay \(model.amount.money())").bold() }
                        Spacer()
                    }
                }
                .disabled(!model.canPay)
            } footer: {
                Text("Secured by PaymentModule. The access token comes from LoginModule through ModuleKit.")
            }
        }
        .formStyle(.grouped)
        .moduleInlineNavigationTitle("Payment")
        .navigationDestination(for: PaymentRoute.self) { route in
            switch route {
            case let .receipt(receipt, finishesJourney):
                PaymentResultView(receipt: receipt, moduleName: moduleName, onDone: finishesJourney ? { @MainActor in onFinish(.completed(receipt)) } : nil)
            case .addCard:
                AddCardView(dependencies: model.dependencies)
            }
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { onFinish(.cancelled) }
                    .disabled(model.isPaying || paidReceipt != nil)
            }
        }
        .interactiveDismissDisabled(model.isPaying || paidReceipt != nil)
        .task { model.resolver.trackScreen("Payment.PaymentPage") }
        .onAppear {
            // Runs on first appearance and again when coming back from "Add a card".
            Task { await model.load() }
        }
    }

    private var addOnsSection: some View {
        Section {
            ForEach(PaymentAddOn.all) { addOn in
                HStack(spacing: 12) {
                    Image(systemName: addOn.systemImage)
                        .foregroundStyle(.green)
                        .frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(addOn.title)
                        Text(addOn.subtitle).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if model.addedAddOnIDs.contains(addOn.id) {
                        Button("Remove") { Task { await model.remove(addOn) } }
                            .buttonStyle(.bordered)
                    } else {
                        Button("+\(addOn.price.money())") { Task { await model.add(addOn) } }
                            .buttonStyle(.borderedProminent)
                            .tint(.green)
                    }
                }
            }
        } header: {
            Text("Recommended add-ons")
        } footer: {
            Text("Added with CartModuleLogicProviders.addToCart from inside PaymentModule, without importing CartModule.")
        }
    }

    private func moduleName(_ module: ModuleIdentifier) -> String {
        model.resolver.descriptor(for: module)?.displayName ?? module.rawValue
    }

    private func signIn() async {
        let outcome = await router.startJourney(
            LoginModuleJourneys.signIn,
            using: [LoginModuleJourneys.DataKeys.reason: "Sign in to complete your payment."]
        )
        if outcome.isCompleted {
            await model.load()
        }
    }

    private func pay() async {
        // Login logic again: ask for a session before charging.
        if await !model.resolver.login.isAuthenticated() {
            await signIn()
            guard await model.resolver.login.isAuthenticated() else { return }
        }
        guard let receipt = await model.pay() else { return }
        paidReceipt = receipt
        router.push(PaymentRoute.receipt(receipt, finishesJourney: true))
    }
}
