import Foundation
import ModuleKit

/// A model Cart read from another module's logic, with the module that answered: the
/// `module` field of `ModuleKitLogicResponse`. The cart screen shows it next to the data.
struct FromModule<Model: Sendable>: Sendable {
    let module: String
    let model: Model
}

extension FromModule: Equatable where Model: Equatable {}

extension ModuleKitLogicResponse {
    /// The response model as `Model`, tagged with the module that answered.
    func decodeFromModule<Model: Decodable & Sendable>(_ type: Model.Type) throws -> FromModule<Model> {
        FromModule(module: module, model: try decode(Model.self))
    }
}
