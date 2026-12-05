# Widgets (home screen, lock screen, desktop)

Every widget reads the same small set of text values (names, day count, next special day, pinned
note, mood and the accent colours). The app writes them whenever something changes and again when
it comes back to the foreground. Widgets only display; tapping one opens the app.

## What's available

| Widget | What it shows | Android | iPhone / iPad / Mac |
|---|---|---|---|
| **Together** | Both names, the number of days together and the start date, on the accent gradient | 2×2, resizable | small, medium |
| **Next day** | The next special day, how long until it and its date | 2×2, resizable | small, medium |
| **Love note** | The pinned note, who wrote it and your partner's mood | 2×2, resizable | small, medium |

| Platform | Extra |
|---|---|
| iPhone Lock Screen | **Together** (circular, rectangular, inline) and **Next day** (rectangular, inline). The note stays off the Lock Screen. |
| Mac and Windows | A small card that stays on top of other windows: Settings → Desktop → Mini widget. It needs no setup. |

Until the app has written anything, every widget shows "Open Dearly to get started".

## How to add a widget

- **Android:** touch and hold an empty spot on the home screen → **Widgets** → **Dearly**, then drag
  one onto the screen. Touch and hold a placed widget to resize it.
- **iPhone / iPad Home Screen:** touch and hold an empty area → **Edit** → **Add Widget** → **Dearly**,
  then swipe to choose a widget and size.
- **iPhone Lock Screen:** touch and hold the Lock Screen → **Customize** → **Lock Screen** → tap the
  widget area (or the line above the clock) → **Dearly**.
- **Mac:** click the date in the menu bar → **Edit Widgets** → **Dearly**.
- **Mac and Windows desktop card:** in the app, Settings → Desktop → Mini widget.

Android works as soon as the app is installed. iPhone, iPad and Mac need the one-time Xcode step below.

## Where the code lives

| Platform | Files |
|---|---|
| Flutter | `lib/services/widget_bridge.dart` builds the values and refreshes the widgets; the ids are in `lib/core/config.dart` |
| Android | `android/app/src/main/kotlin/app/dearly/dearly/widget/` (one `*WidgetReceiver` per widget), `res/layout/widget_*.xml`, `res/xml/*_widget_info.xml`, `res/drawable/widget_*.xml` |
| iPhone / iPad / Mac | `ios/DearlyWidget/DearlyWidget.swift` (all three widgets), `ios/DearlyWidget/DearlyWidget.entitlements`, `macos/DearlyWidget/DearlyWidget.entitlements` |
| Mac app | `macos/Runner/MainFlutterWindow.swift` (the `app.dearly/widgets` channel) |

Android receivers: `app.dearly.dearly.widget.TogetherWidgetReceiver`, `NextDayWidgetReceiver`,
`NoteWidgetReceiver`.
iOS kinds: `DearlyTogether`, `DearlyNextDay`, `DearlyNote`.
Adding a widget means adding it to `AppConfig.androidWidgets` / `AppConfig.iosWidgets` so it refreshes.

---

## iPhone, iPad and Mac (WidgetKit)

Xcode has to add the widget extension target once. On a Mac with **Xcode 27 or later** (the project builds against the iOS 27 and macOS 27 SDKs):

1. `open ios/Runner.xcworkspace`
2. **File → New → Target… → Widget Extension**. Name it `DearlyWidgets`. Do not name it
   `DearlyWidget`: that folder already holds the source and Xcode would write its template into it.
   Untick "Include Live Activity", "Include Control" and "Include Configuration App Intent". Finish, then
   **Activate** the scheme when asked.
3. Delete the Swift files Xcode generated in the new `DearlyWidgets` group. Then
   **File → Add Files to "Runner"…**, pick `ios/DearlyWidget/DearlyWidget.swift`, leave it where it
   is (no copy) and tick only the **DearlyWidgetsExtension** target.
4. Select the **DearlyWidgetsExtension** target → General → Minimum Deployments: **iOS 17.0**.
5. App Group, on **both** the **Runner** and **DearlyWidgetsExtension** targets:
   Signing & Capabilities → **+ Capability → App Groups** → add `group.app.dearly.dearly`.
   For the widget target you can instead set Build Settings → Code Signing Entitlements to the
   ready-made `DearlyWidget/DearlyWidget.entitlements`.
   (If you change the group, also change `AppConfig.appGroupId` in `lib/core/config.dart`,
   `Snapshot.appGroup` in the Swift file and `appGroup` in `macos/Runner/MainFlutterWindow.swift`.)
6. Build and run. Add widgets from the Home Screen or Lock Screen editor.

If the build stops with "Cycle inside Runner", open the **Runner** target → Build Phases and drag
**Embed Foundation Extensions** above **Thin Binary**.
Before uploading to the App Store, give the widget target the same Version and Build as the app.

**Mac:** open `macos/Runner.xcworkspace` and repeat steps 2–6 for the macOS project. Add the same
`ios/DearlyWidget/DearlyWidget.swift`, set Minimum Deployments to macOS 14.0, and use App Group
`group.app.dearly.dearly` on both targets (`macos/DearlyWidget/DearlyWidget.entitlements` is the
widget's ready-made file, with the App Sandbox a Mac widget needs). Lock Screen widgets are
iOS-only and are compiled out on the Mac.

home_widget has no macOS side, so on the Mac `WidgetBridge` hands the values to the widget
through the `app.dearly/widgets` channel in `macos/Runner/MainFlutterWindow.swift` (method
`update` with a map of the keys below), which saves them in the App Group and reloads the widgets.
Tapping a Mac widget brings the app to the front.

## Links widgets open

Widgets open the app with `dearly://` links (on iOS with a `?homeWidget` query so the
home_widget plugin passes them on). The app handles them in `WidgetBridge._open`, which hands the
host to `Nav.openTarget`.

| Link | Opens | Used by |
|---|---|---|
| `dearly://home` | Home | Together |
| `dearly://days` | Special days | Next day |
| `dearly://notes` | Notes | Love note |

## Data keys

All values are strings and may be empty. Android keeps them in home_widget's
`HomeWidgetPreferences`; iPhone, iPad and Mac keep them in the `UserDefaults` of the App Group
`group.app.dearly.dearly`.

| Key | Example | Shown by |
|---|---|---|
| `names` | `Sam & Alex` | Together |
| `days` | `412` | Together |
| `days_label` | `days together` | Together |
| `since` | `Since 14 Feb 2025` | Together |
| `next_title` | `Our anniversary` | Next day |
| `next_when` | `in 12 days` | Next day |
| `next_date` | `14 Feb 2027` | Next day |
| `note` | `Dinner at ours tonight. I am cooking.` | Love note |
| `note_from` | `From Alex` | Love note |
| `mood` | `Happy` | Love note |
| `accent` | `#E8365D` | All (accent colour, gradient start) |
| `accent2` | `#FF8F70` | Together (gradient end) |

- `names` empty means nothing has been written yet: every widget shows "Open Dearly to get started".
- `days` empty: Together shows `days_label` as its message (for example "Add your start date").
- `next_title` empty: Next day shows "Add a special day in Dearly to see it here".
- `note` empty: Love note shows "Pin a note in Dearly to see it here".
- `accent` and `accent2` are `#RRGGBB`; anything else falls back to rose `#E8365D` and `#FF8F70`.
- The values are finished display text. Widgets do no date maths, so `days` and `next_when` change
  the next time the app runs.
