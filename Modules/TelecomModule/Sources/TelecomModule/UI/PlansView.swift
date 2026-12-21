import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 2: available plans.
struct PlansView: View {
    @EnvironmentObject private var router: Router
    @State private var plans: [TelecomPlanModel] = []
    @State private var activePlanID: String?

    let dependencies: TelecomDependencies

    var body: some View {
        List {
            ForEach(plans) { plan in
                Button {
                    router.push(TelecomRoute.plan(id: plan.id))
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: plan.systemImage)
                            .font(.title3)
                            .foregroundStyle(.blue)
                            .frame(width: 44, height: 44)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.blue.opacity(0.1)))
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(plan.name).font(.headline)
                                if plan.isPopular { Text("Popular").font(.caption2.bold()).foregroundStyle(.blue) }
                                if plan.id == activePlanID { Text("Current").font(.caption2.bold()).foregroundStyle(.green) }
                            }
                            Text("\(plan.dataDescription) · \(plan.minutes) min · \(plan.validityDays) days")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(plan.price.money()).monospacedDigit()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .moduleInlineNavigationTitle("Plans")
        .navigationDestination(for: TelecomRoute.self) { route in
            if case .plan(let id) = route {
                PlanDetailView(dependencies: dependencies, planID: id)
            }
        }
        .task {
            dependencies.resolver.trackScreen("Telecom.Plans")
            plans = (try? await dependencies.service.plans()) ?? []
            activePlanID = try? await dependencies.useCases.lineBalance().activePlanID
        }
    }
}

/// Screen 3: plan details, paid through PaymentModule's direct-payment journey.
struct PlanDetailView: View {
    @EnvironmentObject private var router: Router
    @State private var plan: TelecomPlanModel?
    @State private var result: String?
    @State private var errorMessage: String?

    let dependencies: TelecomDependencies
    let planID: String

    var body: some View {
        Form {
            if let plan {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: plan.systemImage).font(.system(size: 44)).foregroundStyle(.blue)
                        Text(plan.name).font(.title2.bold())
                        Text("\(plan.price.money()) / \(plan.validityDays) days").foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                Section("Included") {
                    Label(plan.dataDescription, systemImage: "antenna.radiowaves.left.and.right")
                    Label("\(plan.minutes) minutes", systemImage: "phone")
                    ForEach(plan.highlights, id: \.self) { Label($0, systemImage: "checkmark") }
                }
                if let result {
                    Section { Label(result, systemImage: "checkmark.seal.fill").foregroundStyle(.green) }
                }
                if let errorMessage {
                    Section { Label(errorMessage, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red) }
                }
                Section {
                    Button {
                        Task { await subscribe(to: plan) }
                    } label: {
                        Text("Subscribe for \(plan.price.money())").bold().frame(maxWidth: .infinity)
                    }
                } footer: {
                    Text("Opens PaymentModule's payment page as a journey. TelecomModule never imports PaymentModule.")
                }
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .formStyle(.grouped)
        .moduleInlineNavigationTitle(plan?.name ?? "Plan")
        .task {
            dependencies.resolver.trackScreen("Telecom.PlanDetail", parameters: ["planID": planID])
            plan = try? await dependencies.service.plan(id: planID)
        }
    }

    private func subscribe(to plan: TelecomPlanModel) async {
        errorMessage = nil
        // Login logic first: the plan goes on the signed-in user's line.
        if await !dependencies.resolver.login.isAuthenticated() {
            let login = await router.startJourney(
                LoginModuleJourneys.signIn,
                using: [LoginModuleJourneys.DataKeys.reason: "Sign in to change your mobile plan."]
            )
            guard login.isCompleted else { return }
        }
        let payment = await router.startJourney(
            PaymentModuleJourneys.directPayment,
            using: [
                PaymentModuleLogicProviders.DataKeys.amount: plan.price,
                PaymentModuleLogicProviders.DataKeys.reference: "telecom.plan.\(plan.id)",
                PaymentModuleLogicProviders.DataKeys.summary: "Mobile plan · \(plan.name)",
            ]
        )
        switch payment {
        case .completed:
            do {
                let phone = try await dependencies.useCases.phoneNumber()
                _ = await dependencies.useCases.activate(plan, phone: phone)
                result = "\(plan.name) is now active on \(phone)."
            } catch {
                errorMessage = error.localizedDescription
            }
        case .failed(let message):
            errorMessage = message
        case .cancelled:
            break
        }
    }
}
