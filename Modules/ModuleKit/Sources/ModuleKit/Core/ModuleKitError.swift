import Foundation

/// Errors raised by the registry, the logic clients and module implementations.
public enum ModuleKitError: Error, Equatable, Sendable, LocalizedError {
    /// The module is registered but implements nothing for the requested API, screen or journey.
    case providerNotRegistered(String)
    /// The module was never registered with the registry.
    case moduleNotRegistered(ModuleIdentifier)
    /// The same module identifier was registered twice.
    case moduleAlreadyRegistered(ModuleIdentifier)
    /// A module supplied two implementations of the same API, screen or journey contract.
    case duplicateProvider(String)
    /// A module tried to implement a contract that names another module as its owner.
    case contractOwnerMismatch(contract: String, owner: ModuleIdentifier, registeredBy: ModuleIdentifier)
    /// A required `additionalData` key is missing.
    case missingAdditionalData(key: String, expected: String)
    /// An `additionalData` value has the wrong type.
    case invalidAdditionalData(key: String, expected: String, actual: String)
    /// The implementation did not return an output for a requested API.
    case missingOutput(api: String)
    /// The implementation returned a type different from `moduleProvidersApisTypes`.
    case contractViolation(api: String, expected: String, actual: String)
    /// A value could not be read as the receiving module's copy of a contract type: the
    /// caller's mirror of another module's contract no longer matches the owner's.
    case incompatibleModel(context: String, expected: String, actual: String, reason: String)
    /// The operation requires a signed-in user (raised through the Login contract).
    case unauthenticated
    /// A user journey was cancelled by the user.
    case journeyCancelled
    /// A domain error from a module, already localized.
    case failure(String)

    public var errorDescription: String? {
        switch self {
        case .providerNotRegistered(let name):
            "\(name) has no registered implementation."
        case .moduleNotRegistered(let module):
            "\(module) is not registered in this host."
        case .moduleAlreadyRegistered(let module):
            "\(module) is already registered."
        case .duplicateProvider(let name):
            "\(name) already has a registered implementation."
        case let .contractOwnerMismatch(contract, owner, registeredBy):
            "\(contract) belongs to \(owner) but \(registeredBy) tried to implement it."
        case let .missingAdditionalData(key, expected):
            "Missing additionalData[\"\(key)\"] of type \(expected)."
        case let .invalidAdditionalData(key, expected, actual):
            "additionalData[\"\(key)\"] must be \(expected) but was \(actual)."
        case .missingOutput(let api):
            "\(api) returned no output."
        case let .contractViolation(api, expected, actual):
            "\(api) must return \(expected) but returned \(actual)."
        case let .incompatibleModel(context, expected, actual, reason):
            "\(context): \(actual) cannot be read as \(expected) (\(reason))."
        case .unauthenticated:
            "You need to sign in first."
        case .journeyCancelled:
            "The flow was cancelled."
        case .failure(let message):
            message
        }
    }
}
