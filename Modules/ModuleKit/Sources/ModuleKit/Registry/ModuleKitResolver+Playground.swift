import Foundation

extension ModuleKitResolver {
    /// Runs a logic operation identified only by module and name, as discovery tools do
    /// (the module catalog's playground). The call still goes through `ModuleKitLogicClient`,
    /// so contract checks and analytics apply.
    public func executeLogic(
        module: ModuleIdentifier,
        api name: String,
        using additionalData: ModuleKitAdditionalData = [:]
    ) async throws -> any ModuleKitModel {
        for provider in logicProviders(for: module) {
            if let output = try await run(provider, api: name, using: additionalData) {
                return output
            }
        }
        throw ModuleKitError.providerNotRegistered("\(module.rawValue).\(name)")
    }

    /// Opens the existential so the contract's `Api` type can be rebuilt from its raw value.
    private func run<Provider: ModuleKitLogicProvider>(
        _ provider: Provider,
        api name: String,
        using additionalData: ModuleKitAdditionalData
    ) async throws -> (any ModuleKitModel)? {
        guard let api = Provider.Api(rawValue: name) else { return nil }
        let result = try await logic(Provider.Api.self).execute(for: [api], using: additionalData)
        return result[api]
    }
}
