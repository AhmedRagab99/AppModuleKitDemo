# NetworkingModule

Shared HTTP layer for AppModuleKit modules: endpoints, an API client with interceptors, a URLSession transport and an in-process stub server. No dependencies.

This folder is the NetworkingModule package of the
[AppModuleKitDemo](https://github.com/AhmedRagab99/AppModuleKitDemo) monorepo. It has no dependencies.

## Work on it

Check out only this module and the modules it depends on (git sparse checkout), then test it
on an iOS simulator (the package is iOS-only):

```bash
scripts/modules.sh use NetworkingModule
cd NetworkingModule
xcodebuild test -scheme NetworkingModule -destination 'platform=iOS Simulator,name=iPhone 17'
```

Commit and push from the repository root like any other change.
