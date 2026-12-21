import ModuleKit
import NavigationModule
import SwiftUI

/// Internal navigation of TelecomModule.
enum TelecomRoute: Hashable {
    case plans
    case plan(id: String)
    case topUp
    case usage
}

extension Decimal {
    func money(_ currencyCode: String = "USD") -> String {
        formatted(.currency(code: currencyCode))
    }
}

extension TelecomPlanModel {
    var dataDescription: String {
        dataGB >= 999 ? "Unlimited data" : "\(dataGB.formatted()) GB"
    }
}

extension TelecomBalanceModel {
    var dataDescription: String {
        dataTotalGB >= 999 ? "Unlimited" : "\(dataRemainingGB.formatted(.number.precision(.fractionLength(1)))) of \(dataTotalGB.formatted()) GB"
    }
}

/// Shown when the line needs a signed-in user (LoginModule's sign-in journey).
struct TelecomSignInPrompt: View {
    @EnvironmentObject private var router: Router
    let onSignedIn: @MainActor () async -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "simcard").font(.system(size: 44)).foregroundStyle(.blue)
            Text("Your line lives in your account").font(.headline)
            Text("Sign in to see your balance, plans and usage.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Sign in") {
                Task {
                    let outcome = await router.startJourney(
                        LoginModuleJourneys.signIn,
                        using: [LoginModuleJourneys.DataKeys.reason: "Sign in to manage your mobile line."]
                    )
                    if outcome.isCompleted { await onSignedIn() }
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}
