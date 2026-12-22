import Foundation

/// The one logic protocol of the super-app. ModuleKit holds no module's operations or models.
///
/// A module that offers logic implements `execute` once, switches on `operation`, reads its
/// input from the JSON `payload` and returns its result as JSON:
/// ```swift
/// struct CartLogic: ModuleKitLogicContract {
///     func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse {
///         switch operation {
///         case "addToCart":
///             let input = try ModuleKitJSON.decode(AddToCartInput.self, from: payload, context: "\(module).\(operation)")
///             return try ModuleKitLogicResponse(module: module, model: await cart.add(input.item))
///         default:
///             throw ModuleKitError.unknownOperation(module: module, operation: operation)
///         }
///     }
/// }
/// ```
/// Another module calls it through its resolver, importing nothing but ModuleKit, and reads
/// the result as its own `Decodable` model with only the fields it needs:
/// ```swift
/// let response = try await resolver.execute(module: "CartModule", operation: "addToCart", payload: ["item": item])
/// let added = try response.decode(AddedToCart.self)
/// ```
/// The compiler does not check operation names or JSON fields across modules: when the owner
/// renames one, a caller fails when the call runs.
public protocol ModuleKitLogicContract: ModuleKitProvider {
    /// Runs `operation` of `module` with `payload` (JSON; empty when the operation takes no
    /// input) and returns the result. Throws `ModuleKitError.unknownOperation` for an
    /// operation the module does not have.
    func execute(module: String, operation: String, payload: Data) async throws -> ModuleKitLogicResponse
}

/// What every logic call returns: `{ "module": "CartModule", "responseModel": <JSON> }`.
public struct ModuleKitLogicResponse: Codable, Sendable, Hashable {
    /// The module that answered.
    public let module: String
    /// The result model, encoded as JSON. Read it with `decode(_:)`.
    public let responseModel: Data

    public init(module: String, responseModel: Data) {
        self.module = module
        self.responseModel = responseModel
    }

    /// A response holding `model` encoded as JSON.
    public init(module: String, model: some Encodable) throws {
        self.init(module: module, responseModel: try ModuleKitJSON.compactEncoder().encode(model))
    }

    /// The result read as the caller's own model. Fields the model leaves out are ignored;
    /// a field it declares must be in the JSON or be optional.
    public func decode<Model: Decodable>(_ type: Model.Type = Model.self) throws -> Model {
        try ModuleKitJSON.decode(Model.self, from: responseModel, context: "\(module) response")
    }
}

extension ModuleKitResolver {
    /// Runs `operation` on the logic of `module` and records a `.logic` analytics event
    /// attributed to the caller (`ECommerceModule → CartModule.addToCart`).
    public func execute(module: String, operation: String, payload: Data = Data()) async throws -> ModuleKitLogicResponse {
        let started = Date()
        do {
            let response = try await logicContract(of: module).execute(module: module, operation: operation, payload: payload)
            trackLogic(module: module, operation: operation, started: started, error: nil)
            return response
        } catch {
            trackLogic(module: module, operation: operation, started: started, error: error)
            throw error
        }
    }

    /// `execute(module:operation:payload:)` with the payload encoded as JSON: a dictionary
    /// (`["itemIDs": ids]`) or a struct for inputs of several types.
    public func execute(module: String, operation: String, payload: some Encodable) async throws -> ModuleKitLogicResponse {
        try await execute(module: module, operation: operation, payload: ModuleKitJSON.compactEncoder().encode(payload))
    }

    /// The logic registered by `module`.
    private func logicContract(of module: String) throws -> any ModuleKitLogicContract {
        let id = ModuleIdentifier(module)
        if let logic = providers(of: (any ModuleKitLogicContract).self).first(where: { $0.module.id == id }) {
            return logic.provider
        }
        throw isRegistered(id) ? ModuleKitError.providerNotRegistered("\(module) logic") : ModuleKitError.moduleNotRegistered(id)
    }

    private func trackLogic(module: String, operation: String, started: Date, error: Error?) {
        var parameters = [
            "caller": callerModule.rawValue,
            "target": module,
            "operation": operation,
            "durationMs": String(Int(Date().timeIntervalSince(started) * 1_000)),
            "status": error == nil ? "success" : "failure",
        ]
        if let error {
            parameters["error"] = error.localizedDescription
        }
        record(ModuleKitAnalyticsEvent(name: "\(module).\(operation)", category: .logic, module: callerModule, parameters: parameters))
    }
}
