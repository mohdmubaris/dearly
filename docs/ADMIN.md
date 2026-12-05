# Admin dashboard and support portal

The website has two tools besides the home page:

| Link | Who it is for | What it does |
| --- | --- | --- |
| `/manage/` | You and other admins | Manage people, couples, support requests, help articles, app content, announcements and app settings |
| `/support/` | Everyone | Help centre with search, a contact form and a person's own requests |

Both are plain HTML, CSS and JavaScript in `site/manage/` and `site/support/`. They share `site/assets/` with the home page, so the colours, light and dark mode and the six accents match the app.

## Demo mode and live mode

With `supabaseUrl` and `supabaseKey` empty in `site/assets/config.js`, both pages run on demo data inside the browser. Nothing is sent anywhere, so you can click through everything safely:

- `/manage/` shows an "Explore with demo data" button instead of a sign-in form.
- `/support/` shows a "Demo" badge, sample requests, and keeps new requests in the browser.

To go live:

1. Set up Supabase and make yourself an admin (see [SETUP.md](SETUP.md), steps 1 to 3).
2. Put the project URL and the `anon` key in `site/assets/config.js`.
3. Open `/manage/` and sign in with the same email and password you use in the app. Accounts that are not admins are told so and signed out.

The database rules do the real protecting: only admins can read the admin data, whatever page is used. If you want an extra lock, most hosts can put a password or an IP allow list in front of the page itself, `/manage/` and `/manage/index.html`. Leave `/manage/js/` open: the support portal shares those scripts, and they hold no data or keys.

## What admins can and cannot see

Admins see accounts, devices, counts and support requests. They never see what couples write or save: notes, moments, photos, places, letters and games stay readable only by the two people in the space. The admin functions in the database return counts for those, never the content.

## The dashboard, section by section

Every list has a filter bar, removable filter chips, "Clear all", a result count and pagination. Filters are kept in the address bar, so a filtered view can be bookmarked or shared with another admin. Press `/` to jump to search and `Esc` to close a panel. Lists turn into cards on a phone.

**Overview**
Key numbers (users, active in 7 days, new in 7 days, couples, paired share, open requests, items, devices), charts for sign-ups and items created over 30 days, devices by platform and items by kind, plus things that need attention: urgent requests, suspended accounts, people inactive for 30 days and maintenance mode.

**Users**
Filter by name or email, status, role, relationship (paired or solo), platform, last active and join date, and sort. Open a person to see their profile, partner, devices, counts and requests. Actions: suspend or reactivate, make or remove admin, sign out all devices, and delete the account (you type to confirm). Select several people to suspend or reactivate them together. Export the filtered list as CSV.

**Couples**
Filter by name or email, state (paired, waiting for a partner, quiet for 30 days) and creation date, and sort. Open a space to see both members and counts. Delete a space (you type to confirm). CSV export.

**Support**
An inbox with tabs for each status (Open, Pending, Resolved, Closed) and filters for priority, category, source (app or web), search and date. Open a request to read the conversation, reply as "Dearly support", or add an internal note that only admins can see. Saved replies insert common answers. Change status and priority from the conversation. New messages arrive live, and unread requests are marked.

**Help articles**
Questions and answers shown in the app and on the support portal. Write the title, answer, category and order, and choose whether it is published. Filter by search, category and published.

**Content**
The daily questions, date ideas, talk cards and In sync pairs the app uses. Add, edit, switch off, delete, or paste many at once (one per line). Only active entries are used. The app loads content when it starts.

**Announcements**
Short messages shown at the top of Home in the app, and to signed-in visitors of the support portal. Pick a level (info, success, warning) and who sees it (everyone, paired or solo), and switch it off without deleting it. A preview shows how it looks. People can dismiss an announcement on their device.

**Activity log**
Every admin action: who did what, to whom and when. Filter by action, admin, date and search, and export as CSV.

**Settings**

| Setting | What happens in the app |
| --- | --- |
| Maintenance mode | Signed-in people see a "Back soon" screen with your message instead of the app, and sync pauses. Everything stays saved on their devices. The support portal shows the message as a notice. |
| Minimum app version | People on an older version see a "Time to update" screen until they update. |
| Support details | The support email and reply hours, shown on the app's Help screen and the support portal's contact page. |
| Feature switches | Games for two, places map, vault, long distance, doodles and time capsules can each be switched off for everyone. The part disappears from the app; nothing is deleted. Locked vault moments stay locked and hidden while the vault is off. |
| Admins | The list of admins, with a way to remove one. The database always keeps at least one admin. |

Changes reach the app within seconds while it is open, and on the next sync otherwise. The app has a "Check again" button on the maintenance and update screens.

## The support portal

- **Help**: search as you type, pick a category, open an answer. Each answer has its own link (`#a=` followed by the article id) to send to people.
- **Contact us**: sign in with the app account, choose a category, write a subject and message. The request lands in the dashboard inbox marked "Web". Password resets happen in the app.
- **My requests**: a person's own requests with a status filter, the conversation, a reply box, and "Mark as solved" or "Reopen". Internal notes never show here.

People can also write from the app (Settings, Help) when sync is on. Those requests are marked "App".

## How a request moves

1. A person writes in. The request is **Open**.
2. You reply. It becomes **Pending**, waiting on them. Internal notes do not change the status.
3. They reply. It is **Open** again.
4. You or they mark it **Resolved**, or you **Close** it.
