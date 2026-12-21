this is a project will be a demo for a project contains multiple spm's modules and each module is a separate spm and each one will be a git submodule as i want the clone to be only the app and each spm will be seperate sub module as project will be a monorepo style and the repo will be used is https://github.com/AhmedRagab99/AppModuleKitDemo and the repo for ios and mac os apps so my spms modules are:

PaymentModule
ECommerceModule
foodMarketPlaceModule
LoginModule
CartModule
TelecomModule
AppModule

and some shared SPMS Modules that will be used in modules if needed:
like :
CachingModule
NetworkingModule
NavigationModule



and there is a spm called ModuleKit that will have a multiple interfaces that every spm will use as the dependancy it contain interfaces and an enum that every spm will supply like example:

```code
enum ModuleProvidersNameSpace  {

}


enum LogicProviderApis {
var  ModuleProvidersApisTypes {
switch LogicProviderApis {
     default:
     return "Did not found Type "

}
}
}

protocol ModuleKitLogicProvider {
    func execute(for providers:[ProviderApis],and using additionalData:[String:Any]) async throws -> LogicProviderApis.CartModuleLogicProviders

}


protocol ModuleKitAnalyticsProvider {
    func log()
}

protocol ModuleKitRegistry {
    /// the protocols array will be all the protocols provided in the modulekit spm to register any module with it from the app or caller side
    func registerModule(for: [{protocols}]) async throws
}


```

and the module will implement the protocol from the ModuleKit like example:

````code
    import ModuleKit
    public enum  CartModuleLogicProviders:LogicProviderApis {
        case addToCart
        case removeItems

        var  ModuleProvidersApisTypes: codable {
            switch self {
                case addToCart:
                    return AddToCartModuleModel
                case removeItems:
                    return String
            }
        }
    }


    struct CartModuleKitModuleKitLogicProviderImpl:  ModuleKitLogicProvider{
         func execute(for providers:[ProviderApis],and using additionalData:[String:Any Sendable]) async throws -> LogicProviderApis.CartModuleLogicProviders {
            switch providers {
                case addToCart:
                return AddToCartUseCase.addToCart(using data:additionalData)
            case removeItems:
                return removeItemsUseCase.addToCart(using data:additionalData)
            }
         }
    }



    ```

````

Rules:
- Application and spm will have deploymnet target as iOS 16.
- each spm module and from 2 to 5 screens
- make sure spm will use each others functions and its implementaion. like i want to execute addToCardLogic inside the payment module and in paymentPage without import the CartModule the implementaion protocols for the cart will be added in the register func from the ModuleKit spm and will provided from callers (SPM Runner,Application )
- make sure that spm runner has some of mock protocols to run but make it in one or two spms modules only like login and Ecommerce
- make sure the login spm logic will be called in all spm as its logic will be used again and again
- each module will be a submodule and has its own git as not included in my development dir unless i add that submodule or fetch the updated one and the main git clone for the repo will be the application only and linked a submodules as the modules will be in the app as dependacy but each module will not have other module as dependacy.
- add more and more protocols ideas to the module kit like analytics,logic,presentaions,journeys etc..
- for the register part make the each module consume the protocols funcotins to be able to use other modules functions and implementaions.
- each module will only have a dpedenacy of a shared spms and  ModuleKit only.

- make sure after you finish to have detailed readme
