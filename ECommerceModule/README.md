# ECommerceModule

AppModuleKit feature module: catalog, product details, search and wishlist.

This folder is the ECommerceModule package of the
[AppModuleKitDemo](https://github.com/AhmedRagab99/AppModuleKitDemo) monorepo. It depends on the folders next to it by path (`../ModuleKit`, `../CachingModule`, `../NetworkingModule`, `../NavigationModule`).

## Work on it

Check out only this module and the modules it depends on (git sparse checkout), then test it
on an iOS simulator (the package is iOS-only):

```bash
scripts/modules.sh use ECommerceModule
cd ECommerceModule
xcodebuild test -scheme ECommerceModule -destination 'platform=iOS Simulator,name=iPhone 17'
```

Commit and push from the repository root like any other change.

## Runner

`Runner/` is a small iOS app that runs this module on its own with mocks of the modules it
talks to:

```bash
cd Runner && xcodegen generate && open ECommerceModuleRunner.xcodeproj
```
