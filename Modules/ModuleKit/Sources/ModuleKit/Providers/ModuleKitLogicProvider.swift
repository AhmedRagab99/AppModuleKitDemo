import Foundation

// MARK: - Logic APIs (the enum every module supplies)

/// The list of business operations a module exposes. Each case is one operation.
///
/// The module that implements the operations declares the enum in its own contract file:
/// ```swift
/// // CartModule/Sources/CartModule/Contract/CartContract.swift
/// public enum CartModuleLogicProviders: String, LogicProviderApis {
///     case addToCart, removeItems
///     public static let moduleIdentifier: ModuleIdentifier = .cart
///     public var moduleProvidersApisTypes: any ModuleKitModel.Type {
///         switch self {
///         case .addToCart: AddToCartModuleModel.self
///         case .removeItems: String.self
///         }
///     }
/// }
/// ```
/// A module that calls Cart declares a mirror with the cases it uses. The registry routes
/// a call by `moduleIdentifier` and the case's raw value, so both enums must spell them
/// the same way.
public protocol LogicProviderApis: RawRepresentable, CaseIterable, Hashable, Sendable where RawValue == String {
    /// The module that implements these operations.
    static var moduleIdentifier: ModuleIdentifier { get }

    /// The `Codable` type each operation returns (`ModuleProvidersApisTypes` in the spec).
    ///
    /// The registry checks the implementation's outputs against the owner's declaration,
    /// then converts them to the type the caller's mirror declares.
    var moduleProvidersApisTypes: any ModuleKitModel.Type { get }

    /// `additionalData` keys the operation cannot run without.
    var requiredAdditionalDataKeys: [String] { get }

    /// The type of each `additionalData` value the operation reads (owner) or sends
    /// (mirror). Optional: declared types let `ModuleKitContractUsage` check that a
    /// caller's copy of an input model can be read as the owner's.
    var additionalDataTypes: [String: any ModuleKitModel.Type] { get }
}

extension LogicProviderApis {
    public var requiredAdditionalDataKeys: [String] { [] }
    public var additionalDataTypes: [String: any ModuleKitModel.Type] { [:] }

    /// `"CartModule.addToCart"`.
    public var qualifiedName: String { "\(Self.moduleIdentifier.rawValue).\(rawValue)" }

    /// The raw values of every case, which is what calls are routed by.
    public static var apiNames: [String] { allCases.map(\.rawValue) }

    /// Human readable description of every operation, used by the module catalog.
    public static var apiCatalog: [ModuleKitLogicApiDescription] {
        allCases.map { api in
            ModuleKitLogicApiDescription(
                module: moduleIdentifier,
                contract: String(describing: Self.self),
                name: api.rawValue,
                outputType: String(describing: api.moduleProvidersApisTypes),
                requiredKeys: api.requiredAdditionalDataKeys
            )
        }
    }
}

/// Describes one logic operation for discovery UIs (module catalog / logic playground).
public struct ModuleKitLogicApiDescription: ModuleKitModel, Hashable, Identifiable {
    public let module: ModuleIdentifier
    public let contract: String
    public let name: String
    public let outputType: String
    public let requiredKeys: [String]

    public var id: String { "\(contract).\(name)" }
    public var canRunWithoutInput: Bool { requiredKeys.isEmpty }
}

// MARK: - Logic provider (the implementation every module supplies)

/// Executes the operations of one `LogicProviderApis` contract.
///
/// Implemented by the module that owns the contract (`CartModuleKitLogicProviderImpl`)
/// and consumed by any other module through `resolver.logic(CartModuleLogicProviders.self)`,
/// where `CartModuleLogicProviders` is the caller's own mirror of Cart's enum.
public protocol ModuleKitLogicProvider<Api>: ModuleKitProvider {
    associatedtype Api: LogicProviderApis

    /// Runs `providers` in order with the shared `additionalData` and returns one output per operation.
    func execute(for providers: [Api], using additionalData: ModuleKitAdditionalData) async throws -> ModuleKitLogicResult<Api>
}

extension ModuleKitLogicProvider {
    /// The contract type, available on an existential (`any ModuleKitLogicProvider`).
    public var apiType: any LogicProviderApis.Type { Api.self }

    /// `true` when the contract has an operation named `name`.
    public func implements(_ name: String) -> Bool {
        Api(rawValue: name) != nil
    }
}

// MARK: - Result

/// Outputs produced by `ModuleKitLogicProvider.execute(for:using:)`, keyed by operation.
public struct ModuleKitLogicResult<Api: LogicProviderApis>: Sendable {
    public private(set) var outputs: [Api: any ModuleKitModel] = [:]

    public init() {}

    public init(_ api: Api, output: any ModuleKitModel) {
        outputs[api] = output
    }

    public subscript(api: Api) -> (any ModuleKitModel)? {
        get { outputs[api] }
        set { outputs[api] = newValue }
    }

    /// Typed access to the output of `api`, converted through `Codable` when it is another
    /// module's copy of `T`.
    public func value<T: ModuleKitModel>(for api: Api, as type: T.Type = T.self) throws -> T {
        guard let output = outputs[api] else {
            throw ModuleKitError.missingOutput(api: api.qualifiedName)
        }
        if let typed = output as? T { return typed }
        do {
            return try ModuleKitCodableBridge.convert(output, to: T.self, context: api.qualifiedName)
        } catch {
            throw ModuleKitError.contractViolation(
                api: api.qualifiedName,
                expected: String(describing: T.self),
                actual: String(describing: Swift.type(of: output))
            )
        }
    }

    /// Checks that every requested operation produced the type its contract declares.
    public func validate(requested apis: [Api]) throws {
        for api in apis {
            guard let output = outputs[api] else {
                throw ModuleKitError.missingOutput(api: api.qualifiedName)
            }
            let expected = api.moduleProvidersApisTypes
            guard ObjectIdentifier(Swift.type(of: output)) == ObjectIdentifier(expected) else {
                throw ModuleKitError.contractViolation(
                    api: api.qualifiedName,
                    expected: String(describing: expected),
                    actual: String(describing: Swift.type(of: output))
                )
            }
        }
    }
}
