# CachingModule

Shared persistence helpers for AppModuleKit modules: in-memory, on-disk and preference stores. No dependencies.

This folder is the CachingModule package of the
[AppModuleKitDemo](https://github.com/AhmedRagab99/AppModuleKitDemo) monorepo. It has no dependencies.

## Work on it

Check out only this module and the modules it depends on (git sparse checkout), then test it
on an iOS simulator (the package is iOS-only):

```bash
scripts/modules.sh use CachingModule
cd CachingModule
xcodebuild test -scheme CachingModule -destination 'platform=iOS Simulator,name=iPhone 17'
```

Commit and push from the repository root like any other change.
