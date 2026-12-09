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

The CI job runs on the GitHub `xcode-27` runner (macOS 27, Xcode 27.1 by default) and fails on purpose if `xcrun --sdk iphoneos --show-sdk-version` reports anything below 27. It produces an unsigned `.ipa` for checking the build.

The home screen widgets need a one-time Xcode step to add the widget extension and the App Group. See [WIDGETS.md](WIDGETS.md).

### Signed builds and TestFlight from GitHub

`.github/workflows/ios.yml` ("iOS app") builds a signed App Store `.ipa` and can send it to TestFlight, without a Mac and without certificates or profiles in the repository. Apple signs it in the cloud through an App Store Connect API key.

One-time setup:

1. **Register the app.** In [App Store Connect](https://appstoreconnect.apple.com), Apps, add a new app with the bundle ID `app.dearly.dearly`. If the bundle ID is not in the list, the first run of the workflow registers it; run it once, then add the app.
2. **Create an API key.** App Store Connect, Users and Access, Integrations, App Store Connect API, Team Keys. Create a key with the **Admin** role (cloud signing needs Admin, or App Manager with "Access to Cloud Managed Distribution Certificate"). Download the `AuthKey_XXXXXXXXXX.p8` file. Apple lets you download it only once.
3. **Add four repository secrets** (GitHub, Settings, Secrets and variables, Actions, New repository secret):

| Secret | Value |
| --- | --- |
| `APP_STORE_CONNECT_KEY_ID` | The key ID, for example `2X9R4HXF34` |
| `APP_STORE_CONNECT_ISSUER_ID` | The Issuer ID shown above the list of keys |
| `APP_STORE_CONNECT_KEY` | The whole text of the `.p8` file, including the `BEGIN` and `END` lines |
| `APPLE_TEAM_ID` | Your 10-character Team ID from developer.apple.com, Account, Membership details |

To build: GitHub, Actions, **iOS app**, Run workflow. Tick "Send the signed build to TestFlight" to upload it as well. The build number is the run number unless you type one; each upload to App Store Connect needs a higher build number than the last. The version name comes from `version:` in `pubspec.yaml`.

Without the secrets the workflow still runs and gives an unsigned `.ipa`, with the missing steps listed in the run summary.

Good to know:

- Signing for the archive step creates an "Apple Development" certificate on the fresh runner each time. If Certificates, Identifiers and Profiles fills up with ones named "Created via API", revoke the old ones; it does not affect apps already built.
- Sign in with Apple is switched on in `ios/Runner/Runner.entitlements`; automatic signing adds the capability to the App ID for you.
- The workflow only starts when you press Run, so it never uses minutes on its own.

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

`.github/workflows/ios.yml` runs only when you start it (see "Signed builds and TestFlight from GitHub" above) and gives `dearly-ios-<version>-<build>`: a signed ipa, or an unsigned one when the signing secrets are missing.

Settings come from the repository: add `SUPABASE_URL` and `SUPABASE_KEY` as secrets, and optionally `SUPPORT_URL`, `MAP_TILES`, `MAP_TILES_DARK`, `MAP_CREDIT`, `SOCIAL_SIGN_IN`, `GOOGLE_IOS_CLIENT_ID` and `GOOGLE_WEB_CLIENT_ID` as variables (Settings > Secrets and variables > Actions). Without them the builds run in local mode.
