# NavigationModule

Shared navigation for AppModuleKit modules: a `Router` per navigation stack that pushes a module's own screens and the ModuleKit destinations that deep links, widgets and search results carry.

This folder is the NavigationModule package of the
[AppModuleKitDemo](https://github.com/AhmedRagab99/AppModuleKitDemo) monorepo. It depends on the folders next to it by path (`../ModuleKit`).

## Work on it

Check out only this module and the modules it depends on (git sparse checkout), then test it
on an iOS simulator (the package is iOS-only):

```bash
scripts/modules.sh use NavigationModule
cd NavigationModule
xcodebuild build -scheme NavigationModule -destination 'platform=iOS Simulator,name=iPhone 17'
```

Commit and push from the repository root like any other change.
