# Ourly

Everything about the one you love, in one private space for two.

Ourly is a couples app for Android, iPhone and iPad, Mac, Windows and the web, built from one Flutter codebase. It comes with a website (home page, admin dashboard and support portal) and an optional Supabase backend that syncs two phones together.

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

**How the app is laid out**
- **Home**: moods first, then days together, Send some love, the next special day, today's question, ideas for you, the pinned love note, On this day, This week I loved, Dreams, long distance clocks and reminders.
- **Your partner's notebook** (the tab shows their first name): everything you know about them, in groups.
- **Moments**: the timeline, places and locked memories.
- **Play**: Music together, Watch together and games for two.
- **Days**: special days and reminders.
- **Dreams** opens from Home, Moments and Days: a bucket list, goals and a vision board.
- A floating chat button for couples who have both joined.

**Just me or both of us**
- The first run asks how Ourly will be used, with the features of each choice listed.
- **Just me**: a private notebook about your partner that they never hear about. You get their favourites, special days and reminders, moments, places, Dreams, the vault, long distance, and a "Do you know?" card that asks one missing detail at a time. Questions to ask, the Date idea picker, the Photo puzzle and the Know me quiz let you test yourself.
- **Both of us**: everything above, plus chat, touch, care requests, music together, love notes, time capsules, love taps, moods, the daily question, weekly appreciation, games for two, doodles and pairing.
- Switch any time in Settings, "How you use Ourly". Nothing is deleted when you switch.

**Your partner**
- Notes in clear groups: favourite dishes, drinks and coffee, favourite places, colours, dress colours and style, sizes, flowers, music, films and shows, gift ideas, does not like, allergies, love language, little things.
- Notes can be marked "Only me", so the partner never sees them. Gift ideas are private by default, and Ourly reminds you a week before a birthday or anniversary when you have saved some.

**Pictures and faces**
- Everyone starts with an animated emoji face (jelly, soft shapes, fuzzy or doodle styles, 37 expressions, 14 colours). It blinks, floats, squishes when tapped and bounces when it changes.
- Change it any time to another face or your own photo (gallery or camera, cropped to a circle). Your partner sees it.

**Days and reminders**
- Special days: anniversaries, birthdays, firsts, trips, reunions, with countdown rings and a burst of confetti on the day.
- Reminders that repeat once, daily, weekly, monthly or yearly, with device notifications.
- Day counter since you got together.
- The Date idea picker can plan an idea straight onto Days.

**Moments, places and dreams**
- A timeline of moments with photos, dates and places, and On this day on Home.
- Locked memories: special moments that need your passcode to open.
- A map of your places (memories, favourites, wish list) with search and pins.
- Dreams: a bucket list (ticking one off can add a photo to Moments), goals with steps, a target date and reminders, and a vision board of photos and words.

**Close, even far apart**
- Chat with voice notes, reactions, typing dots and a seen mark.
- Touch: five vibration patterns (thinking of you, heartbeat, good news, I need you, call me) and a pad you can both hold at the same time. "I need you" asks "Are you okay?".
- Care and treats: share how you feel (cramps, tired, unwell, sad, stressed, hungry, a craving) and what would help. Your partner gets shop links for your region that open the shop's own app or website already searching, plus your list of go-to orders. Ourly never handles money.
- Music together: save songs and playlists from Spotify, Apple Music, YouTube Music, YouTube, SoundCloud, Deezer, Tidal, Amazon Music or any link, in Current favourites, All-time favourites, your own playlists and All. Make playlists in Ourly and put songs in them while adding. Import a whole playlist by pasting many links or song names at once; songs without a link open a search in the app you pick. Ask to listen together with a synced 3, 2, 1 start. YouTube and YouTube Music play inside Ourly and stay in step (in a browser, tap the video once to start the sound, and tapping the video pauses or resumes for both of you); Spotify and Apple Music open in their own apps at the same moment.
- Watch together: save films, shows and videos from YouTube, Netflix, Prime Video, Disney+, Apple TV, Max, Hulu, JioHotstar, Shahid, Crunchyroll, Vimeo, Twitch or any link. YouTube plays inside Ourly on both phones and stays in step, with a full screen mode. Apps that cannot be controlled from outside (Netflix and the rest) get a shared remote: you both mark yourselves ready, Ourly counts you in to press play at the same moment, shows where you should both be, and when one of you pauses or lines up the time, the other phone buzzes straight away.
- Love taps, a daily mood check-in, a daily question with a streak, and "This week I loved", revealed on Sunday.
- Both local times, the distance between you and live weather in both cities, and a countdown to the next time together.

**Love notes**
- Notes to each other, pinned to Home and the home screen widget.
- Letters that open later: they stay sealed until a chosen date.

**Games for two**
- Tic-tac-hearts, Four in a row, Memory match, Same answer? (this or that, answered apart), Know me quiz (built from your notes), Photo puzzle (with your photos), Questions to ask, Date idea picker and Draw and send.
- Turn based when paired, pass and play on one device otherwise.

**Everywhere**
- Home screen widgets on iPhone and Android (days together, next special day, pinned note, partner's mood, Send love, today's question, chat, listening together, On this day), plus iPhone lock screen and StandBy widgets. See [docs/WIDGETS.md](docs/WIDGETS.md). A small always-on-top widget window on Windows and Mac.
- Alerts from your partner (notes, love, touch, care, chat, listen requests) with a switch for each kind and quiet hours. On iPhone you can reply or send a hug back from the alert. Needs the one-time setup in [docs/PUSH.md](docs/PUSH.md).
- Light, dark and automatic themes. Each of you picks a colour (rose, ruby, sunset, pink, lilac, violet, royal blue), or uses your partner's.
- A warm design: a deep wine page with slowly drifting glows, solid rounded cards, a rose-to-coral gradient with fine grain on the main buttons, a little glass on things that float, the mood cloud with jelly faces, and plain words. Gentle motion that stops when the device asks for reduced motion. See [docs/DESIGN.md](docs/DESIGN.md).
- Splash screens on every platform and a loading screen on the web.

**Accounts and privacy**
- Sign up, sign in, password reset with an emailed code, and a demo mode to try everything without an account.
- Continue with Apple and Continue with Google when sync is on (native on iPhone, Google's native picker on Android, the browser elsewhere). See [docs/SETUP.md](docs/SETUP.md).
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
