# CartModule

AppModuleKit feature module: the shared cart that ECommerce fills and checkout empties.

This folder is the CartModule package of the
[AppModuleKitDemo](https://github.com/AhmedRagab99/AppModuleKitDemo) monorepo. It depends on the folders next to it by path (`../ModuleKit`, `../CachingModule`, `../NavigationModule`).

## Work on it

Check out only this module and the modules it depends on (git sparse checkout), then test it
on an iOS simulator (the package is iOS-only):

```bash
scripts/modules.sh use CartModule
cd CartModule
xcodebuild test -scheme CartModule -destination 'platform=iOS Simulator,name=iPhone 17'
```

Commit and push from the repository root like any other change.
