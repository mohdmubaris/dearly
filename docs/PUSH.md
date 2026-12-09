# Partner notifications (push)

Push lets one phone tell the other straight away: "Maya sent you a hug", "Maya: home by seven?",
"Maya needs you". It is optional. Ourly builds, installs and works fully without it.

## What works without push

- Everything inside the app, and syncing whenever Ourly is open.
- Reminders and special days: these are scheduled on the phone itself and need no server.
- All home screen, Lock Screen and StandBy widgets. Taps on Send love wait in a queue and are sent the
  next time Ourly opens.
- News from your partner appears as soon as Ourly opens or syncs.
- The Android build simply skips Firebase when its four values are missing (it logs "Push is not
  configured for this build, skipping Firebase"). The iPhone build needs nothing either.
- Settings → Notification settings still saves everyone's choices, and shows "Alerts while Ourly is
  open" until a token has been registered.

## How it fits together

1. On a phone, `Push.instance` (`lib/services/push.dart`) asks for notification permission once
   (after pairing), gets the device token and saves it in the `push_tokens` table with
   `{user_id, couple_id, token, platform, updated_at}`. Switching notifications off on that device, or
   signing out, removes its row.
2. When a row is added to `items`, the trigger `items_push` (`supabase/push.sql`) checks whether it is
   worth a notification and, if so, calls the `push` edge function through `pg_net`. Pinning a note
   later, or asking to listen together, also counts.
3. The edge function (`supabase/functions/push/index.ts`) finds the other member of the couple, reads
   their choices from their profile, writes the text and sends it with Firebase Cloud Messaging (Android)
   or Apple Push Notification service (iPhone). Tokens that the services reject as gone are deleted.

Nothing is sent for private items (`private_to`), deleted items, items older than 15 minutes (for
example a batch that syncs after a day offline) or items the recipient wrote themselves.

## What each notification says

| Item | Text | Choice in settings |
|---|---|---|
| Message | **Maya**: the message, or "Maya sent a voice note" (photo, drawing, sticker) | Messages |
| Love tap (ping) | "Maya sent you a hug" (heart, kiss), "Maya is thinking of you" | Love taps and touches |
| Touch | **Maya**: Thinking of you, Heartbeat, Good news, I need you, Call me | Love taps and touches |
| Pinned note | **Maya pinned a note**: the note | Notes |
| Answer | "Maya answered today's question" | Today's question |
| Mood | "Maya is missing you" (feels loved, is happy and so on) | Moods |
| Listen together request | "Maya wants to listen together" | Listen together |
| Care request | "Maya could use some care" | Care requests |

The name is what the recipient calls their partner in Ourly (their nickname for them), otherwise the
partner's own first name.

On Android each touch has its own channel and vibration: soft double tap (thinking of you), slow
two-beat three times (heartbeat), three quick taps (good news), long strong repeating pulses at high
importance (I need you) and a rising buzz (call me). Messages, love taps and notes use the
"Messages, love and notes" channel. People can change any channel in Android's settings.

"I need you" is urgent: high priority on Android and time-sensitive on iPhone, so it can break
through a Focus that allows time-sensitive alerts.

On iPhone, messages, love taps and touches carry two actions: **Reply** (type a message) and **Send a
hug back**. Both open Ourly, which sends the reply or hug straight away. On Android, tapping a
notification opens the matching screen.

## Choices (Settings → Notification settings)

`NotifySettingsPage` saves the choices in the person's profile item under `push`, so they follow them
to every phone and the server can read them:

| Key | Meaning | Default |
|---|---|---|
| `messages`, `love`, `notes`, `question`, `moods`, `listen`, `care` | Partner alerts per kind | on |
| `reminders` | Local reminders and special days | on |
| `quiet` | Quiet hours on | off |
| `quiet_from`, `quiet_to` | `HH:mm` in the person's local time | `22:00`, `08:00` |
| `urgent` | Let "I need you" through quiet hours | on |
| `offset` | Minutes from UTC, kept up to date by the app | |

During quiet hours alerts still arrive, just silently (Android "Quiet hours" channel, iPhone passive
interruption level). "Notifications on this device" is per device and stops everything there.

---

## Owner setup

You need the Supabase CLI, a Firebase project (for Android) and an Apple Developer account (for
iPhone). Keep every key below out of the repository: they go into Supabase secrets, the Supabase
Vault, `config/env.json` (ignored by git) or GitHub secrets and variables.

### 1. Database

In the Supabase dashboard → SQL Editor, run `supabase/schema.sql` if you have not already, then
`supabase/push.sql`. It enables `pg_net`, creates `push_tokens` with row level security (each person
sees only their own tokens) and adds the `items_push` trigger.

### 2. The edge function

```sh
supabase link --project-ref <your-project-ref>
supabase functions deploy push --no-verify-jwt
```

`--no-verify-jwt` is needed because the database calls the function with its own shared secret
instead of a user's sign-in. Make that secret once, for example with `openssl rand -hex 32`, then:

```sh
supabase secrets set PUSH_WEBHOOK_SECRET=<the-secret>
```

and in the SQL Editor:

```sql
select vault.create_secret('https://<your-project-ref>.supabase.co/functions/v1/push', 'push_url');
select vault.create_secret('<the-secret>', 'push_secret');
```

Until both Vault secrets exist the trigger does nothing, so you can run `push.sql` early.

### 3. Android (Firebase Cloud Messaging)

1. In the [Firebase console](https://console.firebase.google.com) create a project and add an
   **Android app** with package name `app.dearly.dearly`. Download `google-services.json`, but do not
   add it to the project: Ourly reads four values instead.
2. Copy the four values into `config/env.json` (start from `config/env.example.json`):

   | Key | Where to find it in `google-services.json` |
   |---|---|
   | `FCM_APP_ID` | `client[0].client_info.mobilesdk_app_id` |
   | `FCM_API_KEY` | `client[0].api_key[0].current_key` |
   | `FCM_PROJECT_ID` | `project_info.project_id` |
   | `FCM_SENDER_ID` | `project_info.project_number` |

   `android/app/build.gradle.kts` turns them into the standard Firebase string resources at build time.
   If any of the four is missing, all four stay empty and push stays off. Instead of `env.json` you can
   put `ourly.fcmAppId`, `ourly.fcmApiKey`, `ourly.fcmProjectId` and `ourly.fcmSenderId` in your own
   `~/.gradle/gradle.properties`.
3. For CI builds add the four as GitHub repository variables `FCM_APP_ID`, `FCM_API_KEY`,
   `FCM_PROJECT_ID` and `FCM_SENDER_ID`, and pass them into `config/env.json` in
   `.github/actions/setup/action.yml` (see "CI" below).
4. Firebase console → Project settings → **Service accounts** → **Generate new private key**. Keep the
   JSON file safe and give it to the function:

   ```sh
   supabase secrets set FCM_SERVICE_ACCOUNT="$(cat path/to/service-account.json)"
   ```

### 4. iPhone (Apple Push Notification service)

1. [Apple Developer](https://developer.apple.com/account) → Certificates, Identifiers & Profiles →
   **Keys** → **+** → tick **Apple Push Notifications service (APNs)** → download the `.p8` key (you
   can only download it once). Note the **Key ID** and your **Team ID**.
2. Give them to the function:

   ```sh
   supabase secrets set APNS_KEY="$(cat AuthKey_ABC123.p8)" APNS_KEY_ID=ABC123 APNS_TEAM_ID=TEAM123456 APNS_BUNDLE_ID=app.dearly.dearly
   ```

3. Builds run from Xcode talk to Apple's sandbox. While you test those, also set
   `APNS_SANDBOX=true`; remove it (or set `false`) for TestFlight and App Store builds. If Apple says a
   token belongs to the other environment, the function tries the other one once before giving up.
4. `ios/Runner/Runner.entitlements` already asks for Push Notifications (`aps-environment`), Time
   Sensitive Notifications and the App Group. With automatic signing Xcode adds these to the App ID the
   first time you build for a device; check Runner → Signing & Capabilities. If signing complains
   about Time Sensitive Notifications, add it there with **+ Capability**, or delete the
   `com.apple.developer.usernotifications.time-sensitive` key: "I need you" then arrives as a normal
   alert. The CI build is unsigned and ignores entitlements.

### 5. CI

The CI build works without any of this. To ship push in CI-built Android apps, add the variables to
the `env:` block at the top of `.github/workflows/build.yml`:

```yaml
  FCM_API_KEY: ${{ vars.FCM_API_KEY }}
  FCM_APP_ID: ${{ vars.FCM_APP_ID }}
  FCM_PROJECT_ID: ${{ vars.FCM_PROJECT_ID }}
  FCM_SENDER_ID: ${{ vars.FCM_SENDER_ID }}
```

and to the `jq` command in `.github/actions/setup/action.yml`:

```sh
--arg fcm_key "$FCM_API_KEY" --arg fcm_app "$FCM_APP_ID" --arg fcm_project "$FCM_PROJECT_ID" --arg fcm_sender "$FCM_SENDER_ID"
```

with `FCM_API_KEY: $fcm_key, FCM_APP_ID: $fcm_app, FCM_PROJECT_ID: $fcm_project, FCM_SENDER_ID: $fcm_sender`
added to the object.

### 6. Check it

1. Install Ourly on two phones, sign in as the two of you and pair.
2. Accept the notification prompt on both. In Supabase → Table Editor → `push_tokens` you should see
   one row per phone.
3. Send a hug from one phone. The other should show "Maya sent you a hug" within a few seconds.

If nothing arrives:

- Supabase → Edge Functions → `push` → Logs shows each call and its result, for example
  `sent 1 of 1`, `turned off` or `no devices`.
- `select status_code, content from net._http_response order by created desc limit 10;` shows what the
  database got back from the function. `401` means `push_secret` and `PUSH_WEBHOOK_SECRET` differ.
- On iPhone, `BadDeviceToken` in the logs usually means `APNS_SANDBOX` does not match the build.

## Limits

- Android notifications are drawn by Ourly's own `PushService`. Some phones with aggressive battery
  savers hold back messages to apps that were swiped away or force-stopped until they are opened again.
- iPhone Reply and Send a hug back open Ourly to send. Android has no notification actions yet.
- A token is tied to one install. Reinstalling Ourly makes a new one; the old one is removed the next
  time a send fails with "gone".
- If someone signs in on a phone that another account used, the database moves that phone's token to
  the new account so the previous person's alerts stop arriving there.
