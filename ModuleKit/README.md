# ModuleKit

The interface library of the AppModuleKit super-app: provider protocols, the module registry and the routing between modules. No dependencies; every other module depends on it.

This folder is the ModuleKit package of the
[AppModuleKitDemo](https://github.com/AhmedRagab99/AppModuleKitDemo) monorepo. It has no dependencies.

## Work on it

Check out only this module and the modules it depends on (git sparse checkout), then test it
on an iOS simulator (the package is iOS-only):

```bash
scripts/modules.sh use ModuleKit
cd ModuleKit
xcodebuild test -scheme ModuleKit -destination 'platform=iOS Simulator,name=iPhone 17'
```

Commit and push from the repository root like any other change.
