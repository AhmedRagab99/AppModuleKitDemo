import Foundation

/// Errors raised by the registry, logic calls and module implementations.
public enum ModuleKitError: Error, Equatable, Sendable, LocalizedError {
    /// The module is registered but implements nothing for the requested logic or screen.
    case providerNotRegistered(String)
    /// The module was never registered with the registry.
    case moduleNotRegistered(ModuleIdentifier)
    /// The same module identifier was registered twice.
    case moduleAlreadyRegistered(ModuleIdentifier)
    /// A module supplied two logic contracts, or two providers of the same screens.
    case duplicateProvider(String)
    /// A module tried to draw screens that name another module as their owner.
    case contractOwnerMismatch(contract: String, owner: ModuleIdentifier, registeredBy: ModuleIdentifier)
    /// The module's logic has no operation with this name.
    case unknownOperation(module: String, operation: String)
    /// A logic payload or response could not be decoded as the reader's model: a field it
    /// requires is missing or has another type.
    case incompatibleModel(context: String, expected: String, actual: String, reason: String)
    /// The operation requires a signed-in user (raised by LoginModule's logic).
    case unauthenticated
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
        case let .unknownOperation(module, operation):
            "\(module) has no logic operation named \(operation)."
        case let .incompatibleModel(context, expected, actual, reason):
            "\(context): \(actual) cannot be read as \(expected) (\(reason))."
        case .unauthenticated:
            "You need to sign in first."
        case .failure(let message):
            message
        }
    }
}
