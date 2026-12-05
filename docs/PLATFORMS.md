# Building for each platform

All platforms build from the same code. Add `--dart-define-from-file=config/env.json` to any build command below to turn on sync (see [SETUP.md](SETUP.md)).

## Android

Needs JDK 17 and the Android SDK with platform 37.

```powershell
flutter build apk --release
flutter build appbundle --release
```

For Google Play, create an upload key, add a `key.properties` file and a release `signingConfig` in `android/app/build.gradle.kts`. Keystores and `key.properties` are ignored by git.

## iPhone and iPad (iOS 27 SDK)

Builds use Xcode 27 or later, which ships the iOS 27 SDK. On a Mac:

```powershell
flutter build ipa --release
```

The CI job runs on the GitHub `xcode-27` runner (macOS 27, Xcode 27.1 by default) and fails on purpose if `xcrun --sdk iphoneos --show-sdk-version` reports anything below 27. It produces an unsigned `.ipa` for checking the build. For TestFlight and the App Store, sign with your Apple Developer team in Xcode, or add your certificate and profile to CI.

The home screen widgets need a one-time Xcode step to add the widget extension and the App Group. See [WIDGETS.md](WIDGETS.md).

## Mac (macOS 27 SDK)

```powershell
flutter build macos --release
```

Also built on the `xcode-27` runner with a check that the macOS SDK is 27 or later. The Mac app is sandboxed with network, location and user-selected file access. For distribution outside the App Store, sign with a Developer ID certificate and notarize.

## Windows

Needs Visual Studio 2022 with the "Desktop development with C++" workload.

```powershell
flutter build windows --release
```

The output is in `build\windows\x64\runner\Release`. Ship the whole folder, or wrap it in an installer (MSIX or Inno Setup).

## Web

```powershell
flutter build web --release --base-href /app/
```

Serve `build/web` at `/app/` next to the `site/` folder (see the README).

## CI

`.github/workflows/build.yml` runs on every push to `main` and on pull requests:

| Job | Runner | Output |
| --- | --- | --- |
| Analyze and test | `ubuntu-latest` | Fails the run on any analyzer issue or failing test |
| Website and web app | `ubuntu-latest` | `dearly-web`: the site with the web app in `app/` |
| Android | `ubuntu-latest` | `dearly-android`: APK and App Bundle |
| Windows | `windows-latest` | `dearly-windows`: the release folder |
| macOS | `xcode-27` | `dearly-macos`: zipped app |
| iOS | `xcode-27` | `dearly-ios-unsigned`: unsigned ipa |

Settings come from the repository: add `SUPABASE_URL` and `SUPABASE_KEY` as secrets, and optionally `SUPPORT_URL`, `MAP_TILES`, `MAP_TILES_DARK` and `MAP_CREDIT` as variables (Settings > Secrets and variables > Actions). Without them the builds run in local mode.
