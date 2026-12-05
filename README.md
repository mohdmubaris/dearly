# Dearly

Everything about the one you love, in one private space for two.

Dearly is a couples app for Android, iPhone and iPad, Mac, Windows and the web, built from one Flutter codebase. It comes with a website (home page, admin dashboard and support portal) and an optional Supabase backend that syncs two phones together.

## What is in this repository

| Folder | What it is |
| --- | --- |
| `lib/` | The Flutter app |
| `test/` | Widget and logic tests |
| `android/`, `ios/`, `macos/`, `windows/`, `web/` | Platform projects, home screen widgets, splash screens |
| `site/` | The website: home page at `/`, admin dashboard at `/manage/`, support portal at `/support/`. The web app is served at `/app/` |
| `supabase/schema.sql` | Database, security rules, storage and support tables for sync |
| `config/env.example.json` | Template for the app settings file |
| `.github/workflows/build.yml` | CI: analyze, test, and build every platform (iOS and macOS on Xcode 27) |
| `docs/` | Setup, platforms, widgets, admin and support guides |

## Features

**Your partner**
- Notes in clear groups: favourite dishes, drinks and coffee, favourite places, colours, dress colours and style, sizes, flowers, music, films and shows, gift ideas, does not like, allergies, love language, little things.
- Notes can be marked "Only me", so the partner never sees them (gift ideas stay a surprise).

**Days and reminders**
- Special days: anniversaries, birthdays, firsts, trips, reunions, with countdown rings.
- Reminders that repeat once, daily, weekly, monthly or yearly, with device notifications.
- Day counter since you got together.

**Moments and places**
- A timeline of moments with photos, dates and places.
- A private vault for special moments, locked behind a passcode.
- A map of your places (memories, favourites, wish list) with search and pins.
- A shared bucket list (travel, food, adventure, home, learn, romance) with progress.

**Love notes**
- Notes to each other, pinned to Home and the home screen widget.
- Time capsule letters that stay sealed until a chosen date.

**Long distance**
- Both local times, the time of day for your partner, the distance between you and live weather in both cities.
- Countdown to the next time together.
- Love taps: heart, hug, kiss and thinking of you, plus a daily mood check-in and a daily question you both answer.

**Games for two**
- Tic-tac-hearts, Four in a row, Memory match, In sync, Know me (a quiz built from your notes), Slide puzzle (with your photos), Talk cards, Date spinner and Doodle (draw and send).
- Turn based when paired, pass and play on one device otherwise.

**Everywhere**
- Home screen widgets on Android, iPhone and Mac: days together, next special day and the pinned love note. A small always-on-top widget window on Windows and Mac.
- Light, dark and automatic themes with six colour choices (rose, sunset, orchid, ocean, mint, berry).
- Glass design, loop animations and smooth transitions. Animations calm down when the device asks for reduced motion.
- Splash screens on every platform and a loading screen on the web.

**Accounts and privacy**
- Sign up, sign in, password reset with an emailed code, and a demo mode to try everything without an account.
- Pair two accounts with a short code. Data syncs between devices and works offline.
- Passcode lock, lock when leaving the app, and full account deletion.
- Help inside the app: questions and answers and, with sync on, support tickets with replies.

**Website, admin and support**
- Home page with a loading animation, loop animations, glass design, a playable mini game and a live colour and theme preview.
- Admin dashboard at `/manage/`: people, couples, support inbox, help articles, app content, announcements and an activity log, with filters on every list and CSV export.
- Remote controls from the dashboard: maintenance mode, minimum app version, support hours and email, and switches that turn games, the places map, the vault, long distance, doodles or time capsules off for everyone.
- Support portal at `/support/`: searchable help, a contact form and each person's own requests.
- Admins never see what couples write or save, only accounts, devices, counts and support requests.

## Run it

You need Flutter 3.50 or later.

```powershell
flutter pub get
flutter run -d chrome
```

Without any settings the app runs fully on the device: everything works and is stored locally, and two phones do not sync. To turn on sync, follow [docs/SETUP.md](docs/SETUP.md), copy `config/env.example.json` to `config/env.json`, fill it in, and run with:

```powershell
flutter run --dart-define-from-file=config/env.json
```

Tests:

```powershell
flutter test
```

## The website

`site/` is plain HTML, CSS and JavaScript, so any static host works. To put everything together on one host:

```powershell
flutter build web --release --base-href /app/ --dart-define-from-file=config/env.json
```

Then upload the contents of `site/` and copy `build/web` into it as `app/`. CI does this for you and uploads the result as the `dearly-web` artifact. Admin and support setup is in [docs/ADMIN.md](docs/ADMIN.md).

## Builds for each platform

See [docs/PLATFORMS.md](docs/PLATFORMS.md). In short: Android and Windows build on any matching machine; iPhone, iPad and Mac builds use Xcode 27 with the iOS 27 and macOS 27 SDKs, which CI enforces on the `xcode-27` runner. Widgets need a one-time Xcode step described in [docs/WIDGETS.md](docs/WIDGETS.md).
