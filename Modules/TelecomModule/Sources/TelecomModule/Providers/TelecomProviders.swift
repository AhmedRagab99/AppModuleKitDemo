import Foundation
import ModuleKit
import SwiftUI

typealias TelecomKeys = TelecomModuleLogicProviders.DataKeys

/// TelecomModule's implementation of `TelecomModuleLogicProviders`.
struct TelecomModuleKitLogicProviderImpl: ModuleKitLogicProvider {
    let dependencies: TelecomDependencies

    func execute(
        for providers: [TelecomModuleLogicProviders],
        using additionalData: ModuleKitAdditionalData
    ) async throws -> ModuleKitLogicResult<TelecomModuleLogicProviders> {
        var result = ModuleKitLogicResult<TelecomModuleLogicProviders>()
        let useCases = dependencies.useCases
        for provider in providers {
            switch provider {
            case .lineBalance:
                result[provider] = try await useCases.lineBalance()
            case .availablePlans:
                result[provider] = try await dependencies.service.plans()
            case .subscribe:
                result[provider] = try await useCases.subscribe(planID: additionalData.value(for: TelecomKeys.planID))
            case .topUp:
                result[provider] = try await useCases.topUp(amount: additionalData.value(for: TelecomKeys.amount))
            }
        }
        return result
    }
}

struct TelecomModuleLifecycleProvider: ModuleKitLifecycleProvider {
    let dependencies: TelecomDependencies

    func handle(_ event: ModuleKitEvent) async {
        if event.name == .cachesDidClear {
            await dependencies.service.reset()
        }
    }
}

/// Screens and deep links of TelecomModule.
struct TelecomModulePresentationProvider: ModuleKitPresentationProvider, ModuleKitDeepLinkProvider {
    let dependencies: TelecomDependencies

    var entryScreen: TelecomModulePresentations { .dashboard }

    @MainActor
    func makeView(for screen: TelecomModulePresentations) -> AnyView {
        switch screen {
        case .dashboard: AnyView(TelecomDashboardView(dependencies: dependencies))
        case .plans: AnyView(PlansView(dependencies: dependencies))
        case .planDetail(let planID): AnyView(PlanDetailView(dependencies: dependencies, planID: planID))
        case .topUp: AnyView(TopUpView(dependencies: dependencies))
        case .usage: AnyView(UsageView(dependencies: dependencies))
        }
    }

    var supportedDeepLinks: [URL] {
        [ModuleKitDeepLink.url("telecom"), ModuleKitDeepLink.url("telecom", "plans"), ModuleKitDeepLink.url("telecom", "topup")]
    }

    func destination(for url: URL) -> ModuleKitDestination? {
        guard url.scheme == ModuleKitDeepLink.scheme, url.host == "telecom" else { return nil }
        let segments = ModuleKitDeepLink.pathSegments(of: url)
        switch segments.first {
        case "plans" where segments.count > 1:
            return ModuleKitDestination(TelecomModulePresentations.planDetail(planID: segments[1]))
        case "plans":
            return ModuleKitDestination(TelecomModulePresentations.plans)
        case "topup":
            return ModuleKitDestination(TelecomModulePresentations.topUp)
        case "usage":
            return ModuleKitDestination(TelecomModulePresentations.usage)
        default:
            return ModuleKitDestination(TelecomModulePresentations.dashboard)
        }
    }
}

struct TelecomModuleWidgetProvider: ModuleKitWidgetProvider {
    let dependencies: TelecomDependencies

    var widgetOrder: Int { 10 }

    @MainActor
    func makeWidget() -> AnyView {
        AnyView(TelecomWidgetView(dependencies: dependencies))
    }
}

struct TelecomModuleSearchProvider: ModuleKitSearchProvider {
    let dependencies: TelecomDependencies

    func search(_ query: String) async throws -> [ModuleKitSearchResult] {
        try await dependencies.service.plans()
            .filter { $0.name.localizedCaseInsensitiveContains(query) || $0.highlights.contains { $0.localizedCaseInsensitiveContains(query) } }
            .map { plan in
                ModuleKitSearchResult(
                    id: "telecom-\(plan.id)",
                    module: .telecom,
                    title: plan.name,
                    subtitle: "\(plan.price.money()) · \(plan.validityDays) days",
                    systemImage: plan.systemImage,
                    destination: ModuleKitDestination(TelecomModulePresentations.planDetail(planID: plan.id))
                )
            }
    }
}
