import ModuleKit

extension CartModule {
    /// The other modules' contracts CartModule uses, through the mirrors in this folder.
    /// The Application's tests check each one against the real owner
    /// (`resolver.verifyContracts(usedBy: CartModule.self)`), so a mirror that drifts fails a test.
    /// Events are not listed: a listener's event name is only a string.
    public static let consumedContracts: [ModuleKitContractUsage] = [
        .logic(LoginModuleLogicProviders.self),
        .journeys([LoginModuleJourneys.signIn]),
        .journeys([PaymentModuleJourneys.checkout]),
        .logic(ECommerceModuleLogicProviders.self),
        .screens([ECommerceModulePresentations.catalog, .productDetail(productID: "sample")]),
        .screens([FoodMarketPlaceModulePresentations.restaurants]),
    ]
}
