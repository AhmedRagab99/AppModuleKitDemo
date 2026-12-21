import Foundation

/// Another module's contract that a module uses through its own mirror of it.
///
/// A module declares these in `ModuleKitModule.consumedContracts`:
/// ```swift
/// public static let consumedContracts: [ModuleKitContractUsage] = [
///     .logic(LoginModuleLogicProviders.self),            // the mirror in Consumed/
///     .journeys([PaymentModuleJourneys.checkout]),
///     .screens([ECommerceModulePresentations.catalog]),
/// ]
/// ```
/// `resolver.verifyContracts(usedBy:)` then checks each mirror against the module that
/// really implements it: every operation exists, the owner's required keys are listed,
/// outputs (and declared inputs) convert between the two copies of each model, and every
/// screen and journey can be opened. The Application's tests run it for every module, so a
/// renamed case or field fails a test instead of a screen.
public struct ModuleKitContractUsage: Sendable, Identifiable {
    /// The module that owns the contract.
    public let provider: ModuleIdentifier
    /// The mirror's type name (`LoginModuleLogicProviders`).
    public let contract: String
    private let check: @Sendable (any ModuleKitResolver) -> ModuleKitContractReport

    public var id: String { "\(provider.rawValue)/\(contract)" }

    init(provider: ModuleIdentifier, contract: String, check: @escaping @Sendable (any ModuleKitResolver) -> ModuleKitContractReport) {
        self.provider = provider
        self.contract = contract
        self.check = check
    }

    /// Checks the mirror against the modules registered in `resolver`.
    public func verify(in resolver: any ModuleKitResolver) -> ModuleKitContractReport {
        guard resolver.isRegistered(provider) else {
            return ModuleKitContractReport(problems: ["\(provider) is not registered, so \(contract) cannot be checked"])
        }
        return check(resolver)
    }

    /// A mirror of a logic contract: every case of `Api` is checked.
    public static func logic<Api: LogicProviderApis>(_ api: Api.Type) -> ModuleKitContractUsage {
        ModuleKitContractUsage(provider: Api.moduleIdentifier, contract: String(describing: Api.self)) { resolver in
            let providers = resolver.logicProviders(for: Api.moduleIdentifier)
            var report = ModuleKitContractReport()
            for mirror in Api.allCases {
                guard let provider = providers.first(where: { $0.implements(mirror.rawValue) }) else {
                    report.problems.append("\(mirror.qualifiedName) is not implemented")
                    continue
                }
                report.merge(provider.compare(with: mirror))
            }
            return report
        }
    }

    /// Screens the module opens with its mirror of the owner's screen enum.
    public static func screens<Screen: PresentationProviderApis>(_ screens: [Screen]) -> ModuleKitContractUsage {
        ModuleKitContractUsage(provider: Screen.moduleIdentifier, contract: String(describing: Screen.self)) { resolver in
            var report = ModuleKitContractReport()
            for screen in screens where !resolver.canShow(screen) {
                report.problems.append("\(Screen.moduleIdentifier) cannot show \(ModuleKitJSON.canonicalString(screen) ?? "\(screen)")")
            }
            return report
        }
    }

    /// Journeys the module starts with its mirror of the owner's journey enum.
    public static func journeys<Journey: JourneyProviderApis>(_ journeys: [Journey]) -> ModuleKitContractUsage {
        ModuleKitContractUsage(provider: Journey.moduleIdentifier, contract: String(describing: Journey.self)) { resolver in
            var report = ModuleKitContractReport()
            for journey in journeys where !resolver.canStart(journey) {
                report.problems.append("\(Journey.moduleIdentifier) cannot start \(ModuleKitJSON.canonicalString(journey) ?? "\(journey)")")
            }
            return report
        }
    }
}

/// What `ModuleKitContractUsage.verify(in:)` found.
public struct ModuleKitContractReport: Sendable, Equatable {
    /// Mismatches between a mirror and its owner. Empty when the mirror matches.
    public var problems: [String] = []
    /// Comparisons that could not be made (no placeholder value for a model).
    public var unchecked: [String] = []

    public init(problems: [String] = [], unchecked: [String] = []) {
        self.problems = problems
        self.unchecked = unchecked
    }

    public var isCompatible: Bool { problems.isEmpty }

    mutating func merge(_ other: ModuleKitContractReport) {
        problems += other.problems
        unchecked += other.unchecked
    }

    mutating func record(_ compatibility: ModuleKitCompatibility, _ subject: String) {
        switch compatibility {
        case .compatible: break
        case .incompatible(let reason): problems.append("\(subject): \(reason)")
        case .unchecked(let reason): unchecked.append("\(subject): \(reason)")
        }
    }
}

extension ModuleKitLogicProvider {
    /// Compares the owner's declaration of one operation with a caller's mirror of it.
    func compare<Mirror: LogicProviderApis>(with mirror: Mirror) -> ModuleKitContractReport {
        var report = ModuleKitContractReport()
        guard let owner = Api(rawValue: mirror.rawValue) else {
            report.problems.append("\(mirror.qualifiedName) is not implemented")
            return report
        }
        let name = mirror.qualifiedName

        let unlisted = Set(owner.requiredAdditionalDataKeys).subtracting(mirror.requiredAdditionalDataKeys).sorted()
        if !unlisted.isEmpty {
            report.problems.append("\(name) requires \(unlisted.joined(separator: ", ")), which the mirror does not list")
        }

        report.record(
            ModuleKitModelSample.compatibility(from: owner.moduleProvidersApisTypes, to: mirror.moduleProvidersApisTypes),
            "\(name) output"
        )

        let ownerInputs = owner.additionalDataTypes
        for (key, sent) in mirror.additionalDataTypes.sorted(by: { $0.key < $1.key }) {
            guard !ownerInputs.isEmpty else {
                report.unchecked.append("\(name) input \"\(key)\": the owner declares no input types")
                continue
            }
            guard let read = ownerInputs[key] else {
                report.problems.append("\(name) input \"\(key)\": the owner does not read it")
                continue
            }
            report.record(ModuleKitModelSample.compatibility(from: sent, to: read), "\(name) input \"\(key)\"")
        }
        return report
    }
}

extension ModuleKitResolver {
    /// Checks every contract `module` uses against the modules registered here. Problems
    /// are prefixed with the module's id (`CartModule → LoginModule.currentUser output: ...`).
    public func verifyContracts(usedBy module: any ModuleKitModule.Type) -> ModuleKitContractReport {
        let consumer = module.descriptor.id.rawValue
        var report = ModuleKitContractReport()
        for usage in module.consumedContracts {
            let found = usage.verify(in: self)
            report.problems += found.problems.map { "\(consumer) → \($0)" }
            report.unchecked += found.unchecked.map { "\(consumer) → \($0)" }
        }
        return report
    }
}
