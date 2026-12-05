# Setup and sync

Dearly works with no backend at all. Everything is saved on the device and the app offers a demo couple to explore. Sync between two people's devices uses [Supabase](https://supabase.com) (database, sign-in, photo storage and live updates).

## 1. Create the Supabase project

1. Create a project at supabase.com.
2. Open **SQL Editor**, paste the whole of `supabase/schema.sql` and run it. It is safe to run again after updates.
3. The script creates the tables, the security rules (each couple can only read its own data), the `media` storage bucket for photos and the support tables used by the admin dashboard and the support portal.

## 2. Sign-in settings

1. **Authentication > Providers > Email**: keep email sign-in on and "Confirm email" on.
2. **Authentication > Email Templates**: the app asks for a 6-digit code rather than a link. Add the code to two templates:
   - **Confirm signup**: include `{{ .Token }}`, for example "Your Dearly code is {{ .Token }}".
   - **Reset password**: include `{{ .Token }}` the same way.
3. For real users, set up your own SMTP sender under **Authentication > SMTP Settings**. The built-in sender is only meant for testing and sends very few emails per hour.

## 3. Make yourself an admin

Sign up once in the app or on the website, then run this in the SQL Editor with your own address:

```sql
update public.profiles set role = 'admin' where email = 'you@example.com';
```

Only admins can open `/manage/`. The database refuses role changes from anyone who is not an admin and always keeps at least one admin.

## 4. Connect the app

Copy `config/env.example.json` to `config/env.json` (this file is ignored by git) and fill in:

| Key | Value |
| --- | --- |
| `SUPABASE_URL` | Project URL from **Project Settings > API** |
| `SUPABASE_KEY` | The `anon` public key from the same page |
| `SUPPORT_URL` | Optional. Where the app sends people for help when they are not signed in, for example `https://your-site/support/` |
| `MAP_TILES` | Optional. Map tile address with `{z}`, `{x}` and `{y}` |
| `MAP_TILES_DARK` | Optional. A dark map style. Without it the light map is darkened in dark mode |
| `MAP_CREDIT` | Optional. The credit line your map provider requires |

Empty values fall back to the defaults. Run or build with `--dart-define-from-file=config/env.json`.

Never put the `service_role` key in the app or the website. The `anon` key is designed to be public; the security rules in the schema protect the data.

## 5. Connect the website

Edit `site/assets/config.js` and set `supabaseUrl` and `supabaseKey` to the same URL and `anon` key. Without them the admin dashboard and the support portal run on demo data so you can look around safely. When CI builds the site (the `dearly-web` artifact), it fills these two values in from the `SUPABASE_URL` and `SUPABASE_KEY` repository secrets for you.

## Maps

The default map uses the public OpenStreetMap tile server, which is fine for development and light use only (see the OpenStreetMap tile usage policy). Before launch, pick a tile provider (MapTiler, Stadia Maps, Thunderforest, Mapbox and others) and set `MAP_TILES` and `MAP_CREDIT`. City search and weather use Open-Meteo and place search uses Nominatim, both free for non-commercial and light use.

## How sync behaves

- Every change is saved on the device first and sent when there is a connection, so the app works offline.
- When both partners edit the same thing, the most recent change wins.
- Photos upload to the private `media` bucket and only the couple can read them.
- Notes marked "Only me" sync to your own devices, and the database rules hide them from your partner.
- In local mode, password reset happens on the device itself; with sync on, it uses the emailed code.
