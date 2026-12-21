import ModuleKit
import NavigationModule
import SwiftUI

/// Screen 1 (entry screen): the user's line.
struct TelecomDashboardView: View {
    @EnvironmentObject private var router: Router
    @State private var balance: TelecomBalanceModel?
    @State private var needsSignIn = false
    @State private var isLoading = true

    let dependencies: TelecomDependencies

    var body: some View {
        List {
            if needsSignIn {
                TelecomSignInPrompt { await load() }
            } else if let balance {
                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(balance.phoneNumber).font(.title3.monospacedDigit().bold())
                        HStack(spacing: 24) {
                            Gauge(value: balance.dataUsageFraction) {
                                Text("Data")
                            } currentValueLabel: {
                                Text("\(Int(balance.dataUsageFraction * 100))%")
                            }
                            .gaugeStyle(.accessoryCircularCapacity)
                            .tint(.blue)
                            VStack(alignment: .leading, spacing: 6) {
                                Label(balance.dataDescription, systemImage: "antenna.radiowaves.left.and.right")
                                Label("\(balance.minutesRemaining) minutes left", systemImage: "phone")
                                Label("Credit \(balance.credit.money(balance.currencyCode))", systemImage: "dollarsign.circle")
                            }
                            .font(.subheadline)
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("Plan") {
                    LabeledContent("Active plan", value: balance.activePlanName ?? "None")
                    if let renewsOn = balance.renewsOn {
                        LabeledContent("Renews", value: renewsOn.formatted(date: .abbreviated, time: .omitted))
                    }
                }

                Section {
                    Button { router.push(TelecomRoute.plans) } label: { Label("Change plan", systemImage: "square.stack.3d.up") }
                    Button { router.push(TelecomRoute.topUp) } label: { Label("Top up credit", systemImage: "plus.circle") }
                    if dependencies.resolver.isEnabled(.telecomUsageInsights) {
                        Button { router.push(TelecomRoute.usage) } label: { Label("Usage insights", systemImage: "chart.bar") }
                    }
                }
            } else if isLoading {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .moduleNavigationTitle("Mobile")
        .navigationDestination(for: TelecomRoute.self) { route in
            switch route {
            case .plans: PlansView(dependencies: dependencies)
            case .plan(let id): PlanDetailView(dependencies: dependencies, planID: id)
            case .topUp: TopUpView(dependencies: dependencies)
            case .usage: UsageView(dependencies: dependencies)
            }
        }
        .task {
            dependencies.resolver.trackScreen("Telecom.Dashboard")
            await load()
            for await _ in dependencies.resolver.events(.sessionDidChange, .featureFlagsDidChange) {
                await load()
            }
        }
        .onAppear { Task { await load() } }
        .refreshable { await load() }
    }

    private func load() async {
        defer { isLoading = false }
        do {
            balance = try await dependencies.useCases.lineBalance()
            needsSignIn = false
        } catch ModuleKitError.unauthenticated {
            balance = nil
            needsSignIn = true
        } catch {
            balance = nil
            needsSignIn = !(await dependencies.resolver.login.isAuthenticated())
        }
    }
}
