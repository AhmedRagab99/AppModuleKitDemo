# LoginModule

AppModuleKit feature module: sign in, sign up, the account screen and the session other modules read by name through ModuleKit.

This folder is the LoginModule package of the
[AppModuleKitDemo](https://github.com/AhmedRagab99/AppModuleKitDemo) monorepo. It depends on the folders next to it by path (`../ModuleKit`, `../CachingModule`, `../NetworkingModule`, `../NavigationModule`).

## Work on it

Check out only this module and the modules it depends on (git sparse checkout), then test it
on an iOS simulator (the package is iOS-only):

```bash
scripts/modules.sh use LoginModule
cd LoginModule
xcodebuild test -scheme LoginModule -destination 'platform=iOS Simulator,name=iPhone 17'
```

Commit and push from the repository root like any other change.

## Runner

`Runner/` is a small iOS app that runs this module on its own with mocks of the modules it
talks to:

```bash
cd Runner && xcodegen generate && open LoginModuleRunner.xcodeproj
```
