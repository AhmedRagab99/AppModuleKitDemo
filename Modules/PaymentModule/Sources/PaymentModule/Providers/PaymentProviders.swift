import Foundation
import ModuleKit
import SwiftUI

typealias PaymentKeys = PaymentModuleLogicProviders.DataKeys

/// PaymentModule's implementation of `PaymentModuleLogicProviders`.
/// TelecomModule calls `.makePayment` directly for top-ups; AppModule reads the history.
struct PaymentModuleKitLogicProviderImpl: ModuleKitLogicProvider {
    let dependencies: PaymentDependencies

    func execute(
        for providers: [PaymentModuleLogicProviders],
        using additionalData: ModuleKitAdditionalData
    ) async throws -> ModuleKitLogicResult<PaymentModuleLogicProviders> {
        var result = ModuleKitLogicResult<PaymentModuleLogicProviders>()
        for provider in providers {
            switch provider {
            case .makePayment:
                let reference = try additionalData.value(for: PaymentKeys.reference, as: String.self)
                result[provider] = try await dependencies.makePayment.makePayment(
                    amount: additionalData.value(for: PaymentKeys.amount),
                    reference: reference,
                    summary: additionalData.optionalValue(for: PaymentKeys.summary) ?? reference,
                    methodID: additionalData.optionalValue(for: PaymentKeys.methodID),
                    sources: additionalData.optionalValue(for: PaymentKeys.sources) ?? []
                )
            case .availablePaymentMethods:
                result[provider] = await dependencies.service.methods(includeApplePay: dependencies.resolver.isEnabled(.paymentApplePay))
            case .transactionHistory:
                result[provider] = await dependencies.service.receipts()
            }
        }
        return result
    }
}

/// Screens and deep links of PaymentModule.
struct PaymentModulePresentationProvider: ModuleKitPresentationProvider, ModuleKitDeepLinkProvider {
    let dependencies: PaymentDependencies

    var entryScreen: PaymentModulePresentations { .paymentMethods }

    @MainActor
    func makeView(for screen: PaymentModulePresentations) -> AnyView {
        switch screen {
        case .paymentMethods: AnyView(PaymentMethodsView(dependencies: dependencies))
        case .addCard: AnyView(AddCardView(dependencies: dependencies))
        case .transactionHistory: AnyView(TransactionHistoryView(dependencies: dependencies))
        }
    }

    var supportedDeepLinks: [URL] {
        [ModuleKitDeepLink.url("payment", "methods"), ModuleKitDeepLink.url("payment", "history")]
    }

    func destination(for url: URL) -> ModuleKitDestination? {
        guard url.scheme == ModuleKitDeepLink.scheme, url.host == "payment" else { return nil }
        switch ModuleKitDeepLink.pathSegments(of: url).first {
        case "history": return ModuleKitDestination(PaymentModulePresentations.transactionHistory)
        case "add-card": return ModuleKitDestination(PaymentModulePresentations.addCard)
        default: return ModuleKitDestination(PaymentModulePresentations.paymentMethods)
        }
    }
}

/// The checkout and direct-payment journeys.
struct PaymentModuleJourneyProvider: ModuleKitJourneyProvider {
    let dependencies: PaymentDependencies

    @MainActor
    func makeJourney(
        _ journey: PaymentModuleJourneys,
        using additionalData: ModuleKitAdditionalData,
        completion: @escaping @MainActor (ModuleKitJourneyOutcome) -> Void
    ) -> AnyView {
        let mode: PaymentPageViewModel.Mode
        switch journey {
        case .checkout:
            mode = .cart
        case .directPayment:
            guard let amount = additionalData.optionalValue(for: PaymentKeys.amount, as: Decimal.self),
                  let reference = additionalData.optionalValue(for: PaymentKeys.reference, as: String.self)
            else {
                return AnyView(ModuleUnavailableView(module: .payment, message: "directPayment needs an amount and a reference."))
            }
            mode = .direct(
                amount: amount,
                reference: reference,
                summary: additionalData.optionalValue(for: PaymentKeys.summary) ?? reference
            )
        }
        return AnyView(PaymentPageView(dependencies: dependencies, mode: mode, onFinish: completion))
    }
}

/// "Last payment" card on the home dashboard.
struct PaymentModuleWidgetProvider: ModuleKitWidgetProvider {
    let dependencies: PaymentDependencies

    var widgetOrder: Int { 50 }

    @MainActor
    func makeWidget() -> AnyView {
        AnyView(PaymentWidgetView(dependencies: dependencies))
    }
}
