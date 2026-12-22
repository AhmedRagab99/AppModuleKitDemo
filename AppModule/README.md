# AppModule

The AppModuleKit super-app shell: tabs, home dashboard, global search, activity feed, settings and the module catalog, all built from what other modules registered.

This folder is the AppModule package of the
[AppModuleKitDemo](https://github.com/AhmedRagab99/AppModuleKitDemo) monorepo. It depends on the folders next to it by path (`../ModuleKit`, `../CachingModule`, `../NavigationModule`).

## Work on it

Check out only this module and the modules it depends on (git sparse checkout), then test it
on an iOS simulator (the package is iOS-only):

```bash
scripts/modules.sh use AppModule
cd AppModule
xcodebuild test -scheme AppModule -destination 'platform=iOS Simulator,name=iPhone 17'
```

Commit and push from the repository root like any other change.
