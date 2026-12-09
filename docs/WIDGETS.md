# Widgets (home screen, lock screen, StandBy, desktop)

Every widget reads one small set of text values that the app writes whenever something changes and
again when it comes back to the foreground. The values are finished display text: widgets do no date
maths and never talk to the internet. Tapping a widget opens Ourly on the matching screen.

## What's available

| Widget | What it shows | Android | iPhone and iPad | Mac |
|---|---|---|---|---|
| **Days together** | Both names, the day count, the start date and a thin bar to the next anniversary, on the purple Days card gradient | 2×2, resizable | small, medium | small, medium |
| **Next day** | The next special day, how long until it and its date | 2×2, resizable | small, medium | small, medium |
| **Love note** | The pinned note and who wrote it | 2×2, resizable | small, medium | small, medium |
| **Partner mood** | Their mood as a little face, for example "Maya, missing you" | 2×2, resizable (face beside the text when wide) | small, medium | small, medium |
| **Send love** | Heart, Hug, Kiss and Thinking buttons | 2×2 grid, a row of four when wide | small, medium (iOS 17 or later) | not offered |
| **Today's question** | The question and where you two stand, for example "Maya answered. Yours unlocks it." | 2×2, resizable | small, medium | small, medium |
| **Chat** | Unread messages from your partner and the latest one | 2×2, resizable | small, medium | small, medium |
| **Listening together** | The song you are listening to together, or one your partner wants to share | 2×2, resizable | small, medium | small, medium |
| **On this day** | A moment from this date in an earlier year, with its photo; on other days a memory from your story | 2×2, resizable | small, medium | small, medium |

All widgets except Days together sit on a deep wine background with a soft glow in your theme colour.
Partner mood glows in the colour of the mood.

### Lock Screen and StandBy (iPhone)

| Widget | Circular | Rectangular | Inline |
|---|---|---|---|
| Days together | Day count inside a ring that fills towards the next anniversary | Names, day count, time to the anniversary | Day count |
| Next day | Days left | Title, countdown, date | Title and countdown |
| Partner mood | Their face | Face, name, mood and when | "Maya, missing you" |
| Chat | Unread count | Unread count and the latest message | Unread count |

Message and note text is marked private, so iOS hides it on a locked phone when the person has
chosen to hide previews. Every small home screen widget can also be used in StandBy (iPhone on its
side while charging).

### Android and the lock screen

Ourly's Android widgets are home screen widgets. Android removed lock screen widgets years ago and
most phones do not allow them, so Android has no lock screen version.

## Send love

Tapping Heart, Hug, Kiss or Thinking does not need the app to be open:

- **Android:** the button sends a home_widget background broadcast. A short background Dart callback
  (`loveTapped` in `lib/services/widget_bridge.dart`, marked `@pragma('vm:entry-point')`) adds the tap
  to the `pending_pings` queue, sets the widget to "Hug sent" and refreshes it.
- **iPhone (iOS 17 or later):** the button runs `SendLoveIntent`, a small App Intent inside the widget
  extension, which adds the tap to the same `pending_pings` queue in the App Group and shows "Hug sent".

The widget then says, honestly, "Maya gets it when Ourly next syncs". A widget cannot sign in or reach
the server on its own, so the love is actually sent the next time Ourly starts or comes back to the
foreground: `WidgetBridge.flushPending()` calls `store.sendPing(type)` for every queued tap, clears
the queue and the "sent" line. If you two are not paired yet, the buttons open Ourly instead.

## Photos (On this day)

`WidgetBridge` picks the memory, loads its first photo through `Media`, shrinks it to 520 px wide and
saves it with `HomeWidget.saveFile('memory_photo', …)`. On iPhone the file lives in the App Group
container (`home_widget/memory_photo.png`), on Android in the app's files folder. Android crops it
to the widget's shape and rounds the corners before showing it. Moments in the locked vault are never
used. With no photo the widget shows the moment's title on the wine background.

## How to add a widget

- **Android:** touch and hold an empty spot on the home screen → **Widgets** → **Ourly**, then drag
  one onto the screen. Touch and hold a placed widget to resize it.
- **iPhone / iPad Home Screen:** touch and hold an empty area → **Edit** → **Add Widget** → **Ourly**,
  then swipe to choose a widget and size.
- **iPhone Lock Screen:** touch and hold the Lock Screen → **Customise** → **Lock Screen** → tap the
  widget area (or the line above the clock) → **Ourly**.
- **StandBy:** turn the charging iPhone on its side, touch and hold a widget stack → **+** → **Ourly**.
- **Mac:** click the date in the menu bar → **Edit Widgets** → **Ourly**.
- **Mac and Windows desktop card:** in the app, Settings → Desktop → Mini widget.

Android works as soon as the app is installed. iPhone, iPad and Mac need the one-time Xcode step below.

## Where the code lives

| Platform | Files |
|---|---|
| Flutter | `lib/services/widget_bridge.dart`: `WidgetBridge.snapshot(store)` builds every value, `WidgetBridge.androidReceivers` and `WidgetBridge.iosKinds` list the widgets it refreshes, `loveTapped` handles Android taps |
| Android | `android/app/src/main/kotlin/app/dearly/dearly/widget/` (one `*WidgetReceiver` per widget, `WidgetData.kt`, `WidgetUi.kt`, `MoodFace.kt`), `res/layout/widget_*.xml`, `res/xml/*_widget_info.xml`, `res/drawable/widget_*.xml` and `ic_widget_*.xml`, `res/values/widget_styles.xml` |
| iPhone / iPad / Mac | `ios/DearlyWidget/DearlyWidget.swift` (all widgets, the mood face and `SendLoveIntent`), `ios/DearlyWidget/DearlyWidget.entitlements`, `macos/DearlyWidget/DearlyWidget.entitlements` |
| Mac app | `macos/Runner/MainFlutterWindow.swift` (the `app.dearly/widgets` channel) |

Android receivers: `app.dearly.dearly.widget.TogetherWidgetReceiver`, `NextDayWidgetReceiver`,
`NoteWidgetReceiver`, `MoodWidgetReceiver`, `LoveWidgetReceiver`, `QuestionWidgetReceiver`,
`ChatWidgetReceiver`, `ListenWidgetReceiver`, `MemoryWidgetReceiver`.
iOS kinds: `DearlyTogether`, `DearlyNextDay`, `DearlyNote`, `DearlyMood`, `DearlyLove`,
`DearlyQuestion`, `DearlyChat`, `DearlyListen`, `DearlyMemory`.
Adding a widget means adding it to those two lists in `WidgetBridge`.

The manifest also registers `es.antonborri.home_widget.HomeWidgetBackgroundReceiver`, which runs
the Send love callback.

---

## iPhone, iPad and Mac (WidgetKit)

Xcode has to add the widget extension target once. On a Mac with **Xcode 27 or later** (the project
builds against the iOS 27 and macOS 27 SDKs):

1. `open ios/Runner.xcworkspace`
2. **File → New → Target… → Widget Extension**. Name it `DearlyWidgets`. Do not name it
   `DearlyWidget`: that folder already holds the source and Xcode would write its template into it.
   Untick "Include Live Activity", "Include Control" and "Include Configuration App Intent". Finish, then
   **Activate** the scheme when asked.
3. Delete the Swift files Xcode generated in the new `DearlyWidgets` group. Then
   **File → Add Files to "Runner"…**, pick `ios/DearlyWidget/DearlyWidget.swift`, leave it where it
   is (no copy) and tick only the **DearlyWidgetsExtension** target.
4. Select the **DearlyWidgetsExtension** target → General → Minimum Deployments: **iOS 17.0**. The
   Send love buttons and StandBy need iOS 17.
5. App Group: the Runner target already asks for `group.app.dearly.dearly` in
   `Runner/Runner.entitlements`. On the **DearlyWidgetsExtension** target set Build Settings → Code
   Signing Entitlements to `DearlyWidget/DearlyWidget.entitlements` (or Signing & Capabilities →
   **+ Capability → App Groups** → `group.app.dearly.dearly`). Check that Signing & Capabilities shows
   the group ticked on both targets.
   (If you change the group, also change `AppConfig.appGroupId` in `lib/core/config.dart`,
   `Snapshot.appGroup` in the Swift file and `appGroup` in `macos/Runner/MainFlutterWindow.swift`.)
6. Build and run. Add widgets from the Home Screen, Lock Screen or StandBy editor.

If the build stops with "Cycle inside Runner", open the **Runner** target → Build Phases and drag
**Embed Foundation Extensions** above **Thin Binary**.
Before uploading to the App Store, give the widget target the same Version and Build as the app.

The widget target is not part of the CI build (`flutter build ios --no-codesign` builds Runner only),
so `DearlyWidget.swift` is compiled for the first time on your Mac. It uses SwiftUI, WidgetKit and
App Intents only; no Flutter code runs in the extension.

**Mac:** open `macos/Runner.xcworkspace` and repeat steps 2–6 for the macOS project. Add the same
`ios/DearlyWidget/DearlyWidget.swift`, set Minimum Deployments to macOS 14.0, and use App Group
`group.app.dearly.dearly` on both targets (`macos/DearlyWidget/DearlyWidget.entitlements` is the
widget's ready-made file, with the App Sandbox a Mac widget needs). Lock Screen families and Send love
are iOS-only and are compiled out on the Mac.

home_widget has no macOS side, so on the Mac `WidgetBridge` hands the values to the widget
through the `app.dearly/widgets` channel in `macos/Runner/MainFlutterWindow.swift` (method
`update` with a map of the keys below), which saves them in the App Group and reloads the widgets.
The Mac widget shows no memory photo.

## Links widgets open

Widgets open the app with `dearly://` links (on iOS with a `?homeWidget` query so the home_widget
plugin passes them on). The app handles them in `WidgetBridge._open`, which hands the host to
`Nav.openTarget`.

| Link | Used by |
|---|---|
| `dearly://home` | Days together |
| `dearly://days` | Next day |
| `dearly://notes` | Love note |
| `dearly://mood` | Partner mood |
| `dearly://love` | Send love (outside the buttons) |
| `dearly://question` | Today's question |
| `dearly://chat` | Chat |
| `dearly://listen` | Listening together |
| `dearly://moments` | On this day |

`Nav.openTarget` falls back to Home for any link it does not know yet.

## Data keys

All values are strings and may be empty. Android keeps them in home_widget's
`HomeWidgetPreferences`; iPhone, iPad and Mac keep them in the `UserDefaults` of the App Group
`group.app.dearly.dearly`.

| Key | Example | Shown by |
|---|---|---|
| `ready` | `1` once signed in, `0` before | All (empty states) |
| `names` | `Sam & Maya` | Days together |
| `partner` | `Maya` | Send love, Partner mood |
| `days` | `1,412` | Days together |
| `days_label` | `days together` | Days together |
| `since` | `Since 14 February 2023` | Days together |
| `days_progress` | `80` (0 to 100) | Days together |
| `days_goal` | `72 days to 4 years` | Days together |
| `next_title` | `Picnic by the lake` | Next day |
| `next_when` | `In 12 days` | Next day |
| `next_date` | `17 December 2026` | Next day |
| `next_days` | `12` | Next day (Lock Screen) |
| `note` | `Counting down to Saturday.` | Love note |
| `note_from` | `From Maya` | Love note |
| `mood` | `Missing you` | Partner mood |
| `mood_id` | `missing` | Partner mood (face) |
| `mood_line` | `Maya, missing you` | Partner mood, Love note |
| `mood_when` | `Today, 09:12` | Partner mood |
| `mood_color` | `#B48CF0` | Partner mood |
| `love_hint` | `Tap to send Maya a little love` | Send love |
| `love_ready` | `1` when paired | Send love |
| `love_status` | `Hug sent` | Send love (set by a tap, cleared after sync) |
| `love_note` | `Maya gets it when Ourly next syncs` | Send love |
| `pending_pings` | `[{"type":"hug","at":"…"}]` | Queue of taps waiting to be sent |
| `question` | `What small thing made you smile this week?` | Today's question |
| `question_state` | `Maya answered. Yours unlocks it.` | Today's question |
| `question_status` | `none`, `me`, `partner` or `both` | Today's question |
| `chat_unread` | `2` | Chat |
| `chat_from` | `Maya` | Chat |
| `chat_last` | `Home by seven?` | Chat |
| `chat_when` | `Today, 17:42` | Chat |
| `listen_title` | `Golden Hour` | Listening together |
| `listen_artist` | `JVKE` | Listening together |
| `listen_state` | `Listening together now` | Listening together |
| `memory_caption` | `On this day` or `A memory` | On this day |
| `memory_title` | `First trip to the coast` | On this day |
| `memory_when` | `2 years ago today` | On this day |
| `memory_photo_id` | media id | Used by the app only |
| `memory_photo` | file path written by `saveFile` | On this day |
| `accent` | `#E8365D` | All (theme colour) |
| `accent2` | `#FF8F70` | Second theme colour |

- `ready` is `0` (or `names` is empty on older installs) until someone signs in: every widget shows
  "Open Ourly to get started".
- `accent` and `accent2` are `#RRGGBB`; anything else falls back to rose `#E8365D` and `#FF8F70`.
- The values only change when the app runs, so counts such as `days` and `next_when` move on the next
  time Ourly opens. Widgets also reload themselves just after midnight.
