import CachingModule
import Foundation
import ModuleKit
import NetworkingModule

/// Public entry point of PaymentModule.
public enum PaymentModule: ModuleKitModule {
    public static let descriptor = ModuleDescriptor(
        id: .payment,
        displayName: "Payments",
        summary: "Payment page, saved cards, receipts and the checkout journey.",
        systemImage: "creditcard",
        placement: .launcher,
        order: 50,
        featureFlags: [.paymentApplePay]
    )

    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver) -> [any ModuleKitProvider] {
        makeProviders(resolver: resolver, cache: DiskCacheStore(namespace: "PaymentModule"), networkLatency: .milliseconds(700))
    }

    /// Same as `makeProviders(resolver:)` with custom infrastructure (tests, runners).
    @MainActor
    public static func makeProviders(resolver: any ModuleKitResolver, cache: any CacheStore, networkLatency: Duration) -> [any ModuleKitProvider] {
        let dependencies = PaymentDependencies(resolver: resolver, cache: cache, networkLatency: networkLatency)
        return [
            PaymentModuleKitLogicProviderImpl(dependencies: dependencies),
            PaymentModulePresentationProvider(dependencies: dependencies),
            PaymentModuleJourneyProvider(dependencies: dependencies),
            PaymentModuleWidgetProvider(dependencies: dependencies),
        ]
    }
}

struct PaymentDependencies: Sendable {
    let resolver: any ModuleKitResolver
    let service: PaymentService

    init(resolver: any ModuleKitResolver, cache: any CacheStore, networkLatency: Duration) {
        let server = StubTransport(latency: networkLatency)
        PaymentBackend.install(on: server)

        // Every payment API call carries the token owned by LoginModule.
        let authorization = ClosureInterceptor { request in
            var request = request
            let token = try await resolver.login.accessToken()
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            return request
        }
        let client = APIClient(
            baseURL: URL(string: "https://payments.api.appmodulekit.dev")!,
            transport: server,
            interceptors: [authorization]
        )
        self.resolver = resolver
        self.service = PaymentService(client: client, cache: cache)
    }

    var makePayment: MakePaymentUseCase {
        MakePaymentUseCase(service: service, resolver: resolver)
    }
}
