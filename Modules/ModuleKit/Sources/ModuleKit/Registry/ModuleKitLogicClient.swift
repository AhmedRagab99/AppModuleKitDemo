import Foundation

/// How a module calls another module's logic:
/// ```swift
/// // PaymentModule/Sources/PaymentModule/Consumed/CartContract.swift declares Payment's
/// // mirror of Cart's contract; PaymentModule never imports CartModule.
/// let cart = resolver.logic(CartModuleLogicProviders.self)
/// let added: AddToCartModuleModel = try await cart.execute(
///     .addToCart,
///     using: [CartModuleLogicProviders.DataKeys.item: item]
/// )
/// ```
/// The client finds the logic provider registered by `Api.moduleIdentifier` whose
/// contract has the requested operations (matched by raw value), checks the required keys
/// of both copies of the contract, checks the outputs against the owner's declared types,
/// converts them to the types `Api` declares, and records a `.logic` analytics event
/// (`PaymentModule → CartModule.addToCart`).
public struct ModuleKitLogicClient<Api: LogicProviderApis>: Sendable {
    public let resolver: any ModuleKitResolver

    public init(resolver: any ModuleKitResolver) {
        self.resolver = resolver
    }

    /// `true` when a registered module implements every operation of `Api`.
    public var isAvailable: Bool {
        (try? resolver.logicProvider(for: Api.moduleIdentifier, implementing: Api.apiNames)) != nil
    }

    /// Runs several operations of the contract in one call.
    public func execute(
        for providers: [Api],
        using additionalData: ModuleKitAdditionalData = [:]
    ) async throws -> ModuleKitLogicResult<Api> {
        let started = Date()
        do {
            try Self.checkRequiredKeys(of: providers, in: additionalData)
            let provider = try resolver.logicProvider(for: Api.moduleIdentifier, implementing: providers.map(\.rawValue))
            let result = try await run(providers, on: provider, using: additionalData)
            track(providers, started: started, error: nil)
            return result
        } catch {
            track(providers, started: started, error: error)
            throw error
        }
    }

    /// Runs one operation and returns its typed output.
    public func execute<Output: ModuleKitModel>(
        _ api: Api,
        using additionalData: ModuleKitAdditionalData = [:],
        as type: Output.Type = Output.self
    ) async throws -> Output {
        try await execute(for: [api], using: additionalData).value(for: api, as: type)
    }

    /// Calls the owner's implementation with the owner's cases, then hands the outputs
    /// back as the caller's types. When the caller uses the owner's own enum, the mapping
    /// is the identity and no value is converted.
    private func run<Provider: ModuleKitLogicProvider>(
        _ apis: [Api],
        on provider: Provider,
        using additionalData: ModuleKitAdditionalData
    ) async throws -> ModuleKitLogicResult<Api> {
        let ownerApis = try apis.map { api in
            guard let ownerApi = Provider.Api(rawValue: api.rawValue) else {
                throw ModuleKitError.providerNotRegistered(api.qualifiedName)
            }
            return ownerApi
        }
        // The owner may require keys the caller's copy of the contract does not list.
        try Self.checkRequiredKeys(of: ownerApis, in: additionalData)

        let ownerResult = try await provider.execute(for: ownerApis, using: additionalData)
        try ownerResult.validate(requested: ownerApis)

        var result = ModuleKitLogicResult<Api>()
        for (api, ownerApi) in zip(apis, ownerApis) {
            guard let output = ownerResult[ownerApi] else {
                throw ModuleKitError.missingOutput(api: api.qualifiedName)
            }
            result[api] = try ModuleKitCodableBridge.convert(output, to: api.moduleProvidersApisTypes, context: api.qualifiedName)
        }
        return result
    }

    private static func checkRequiredKeys<Contract: LogicProviderApis>(of apis: [Contract], in additionalData: ModuleKitAdditionalData) throws {
        for api in apis {
            for key in api.requiredAdditionalDataKeys where additionalData[key] == nil {
                throw ModuleKitError.missingAdditionalData(key: key, expected: "value required by \(api.qualifiedName)")
            }
        }
    }

    private func track(_ apis: [Api], started: Date, error: Error?) {
        var parameters = [
            "caller": resolver.callerModule.rawValue,
            "target": Api.moduleIdentifier.rawValue,
            "apis": apis.map(\.rawValue).joined(separator: ","),
            "durationMs": String(Int(Date().timeIntervalSince(started) * 1_000)),
            "status": error == nil ? "success" : "failure",
        ]
        if let error {
            parameters["error"] = error.localizedDescription
        }
        resolver.record(ModuleKitAnalyticsEvent(
            name: "\(Api.moduleIdentifier.rawValue).\(apis.map(\.rawValue).joined(separator: "+"))",
            category: .logic,
            module: resolver.callerModule,
            parameters: parameters
        ))
    }
}
