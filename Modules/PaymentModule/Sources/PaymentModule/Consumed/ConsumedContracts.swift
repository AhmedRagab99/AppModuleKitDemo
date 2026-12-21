import ModuleKit

extension PaymentModule {
    /// The other modules' contracts PaymentModule uses, through the mirrors in this folder.
    /// The Application's tests check each one against the real owner
    /// (`resolver.verifyContracts(usedBy: PaymentModule.self)`), so a mirror that drifts fails a test.
    /// Events are not listed: a listener's event name is only a string.
    public static let consumedContracts: [ModuleKitContractUsage] = [
        .logic(LoginModuleLogicProviders.self),
        .journeys([LoginModuleJourneys.signIn]),
        .logic(CartModuleLogicProviders.self),
    ]
}
