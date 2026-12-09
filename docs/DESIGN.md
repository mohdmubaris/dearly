# Ourly design

A warm, cosy look for couples: a deep wine page in dark mode (a rose-tinted white in light mode) with soft glows that drift slowly in the theme colour, solid rounded cards, a rose-to-coral gradient on the main buttons and selected states with a little film grain, a few pieces of glass for things that float, and clear words. A few playful pieces sit on top of that on purpose: the mood cloud with jelly faces, the purple days card, the tilted pinned note and the first-run screens.

## Principles

1. **Warm base, slow glows.** Every page sits on `Backdrop`: the base colour with three soft radial glows in the theme colours that move very slowly (28 seconds a loop). Dark mode is a deep wine; light mode is white with a faint rose tint.
2. **Solid cards, a little glass.** Cards (`Panel`) are solid, radius 24, with a thin edge and a soft shadow. Real blur (`Frosted`) is only used for things that float: the bottom bar, the round header buttons, sheets and the chat button.
3. **One theme gradient, with grain.** Main buttons, the selected tab pill, selected segments and pills, progress fills and solid icon tiles use `c.gradient` (the person's colour to its partner shade). `Grainy` adds fine film grain on top of these highlights.
4. **Your colour, or your partner's.** Each person picks a theme colour from the ribbon set (rose, ruby, sunset, pink, lilac, violet, royal blue). It is saved on their profile, so the partner can switch on "Use Maya's colour" in Settings. The app, the glows and the home screen widgets follow the colour in use (`store.themeAccent`).
5. **Plain words.** Every screen says in one line what it is for. Every button says exactly what happens. Fun names always come with a short explanation.
6. **Say who sees it.** When something is shared or kept private, say so next to it ("Maya will see this", "Only you can see them").
7. **Big words, small labels.** Tab headings are bold (w800). Expressive lines, such as today's question and "This week I loved", use the serif display font (`Fonts.display`). Numbers that matter are giant. Section labels stay small and uppercase.
8. **Motion with a reason.** Cards rise in one after another, the days number counts up, rings fill, the tab pill slides, hearts burst when love is sent, a new pinned note wobbles, a partner's new mood bounces, a special day bursts into confetti once, and pull to refresh shows a beating heart. Emoji faces blink, float, squish when tapped and bounce when they change. All of it stops when the device asks for reduced motion.

## Layout of the app

- **Home** (`lib/screens/home.dart`): "Good evening" small and the name big, with round mail and avatar buttons. Then, in order: urgent cards (a partner's care request, my own care status), the **mood cloud** and jelly face grid with a "Not feeling great?" link to Care, the purple **Days together** card, **Send some love** (heart, hug, kiss, thinking, plus "Send a touch" and the last thing the partner sent), a listen-together request if there is one, **Next special day** (a countdown ring, and a link to gift ideas when the day is close), **Today's question** (serif question, answer box, streak chip) or "Do you know?" when solo, **For you**, the **pinned love note**, a new drawing, **On this day**, **This week I loved** (written during the week, revealed on Sunday), the **Dreams** card, **Far apart** clocks and **Reminders**. Wide screens split this into two columns.
- **Partner** (`lib/screens/partner.dart`): the tab carries the partner's first name. The notes categories grid stays as it is: a search bar and two columns of white cards with colourful icon tiles, a chevron and "N notes".
- **Moments** (`lib/screens/moments.dart`): Timeline, Places and Locked, plus a Dreams button in the header.
- **Play** (`lib/screens/play.dart`): the Music together card (in the theme colour) and the black Watch together card first, then the games.
- **Days** (`lib/screens/days.dart`): special days and reminders, with the Dreams card.
- **Dreams** (`lib/screens/dreams.dart`): bucket list, goals and vision board. Opened from Home, Moments and Days, so the bottom bar keeps five tabs.
- **Chat** (`lib/screens/chat.dart`): only for couples who have both joined. The floating chat button (`lib/ui/chat_fab.dart`) bobs and shows a count when there are unread messages.
- **Care** (`lib/screens/care.dart`), **Music** (`lib/screens/music.dart`, with tabs Current, All-time, Playlists and All), **Playlists and import** (`lib/screens/playlists.dart`), **Watch together** (`lib/screens/watch.dart`, with 16:9 posters, the shared remote for apps Ourly cannot control, and a black full screen mode for YouTube in the player), **Touch** (`lib/screens/touch.dart`), **Picture studio** (`lib/screens/avatar.dart`).
- The bottom bar has Home, partner, Moments, Play and Days, with the selected tab in a gradient pill. There is no centre + button; "Add something" lives in the wide side rail.

**First-run screens** (`lib/screens/onboarding.dart`, `setup.dart`, `notify.dart`) keep their layout: a floating tile `Cluster`, a `PhoneMock`, a big centred title and a black pill button. The tiles float in from the centre one after another and drift gently, the phone tilts slowly, the picture and text slide with the page, and the page dots stretch into a gradient pill. After the slides, "She or he?" sets the starting look: She is rose and light, He is violet and dark. The whole app switches as soon as one is tapped, and both stay changeable in Settings. The loading splash and the web loading page open in the saved look (`lib/services/look.dart`).

## Files

| File | What is in it |
| --- | --- |
| `lib/ui/style.dart` | Colours (`context.c`), the theme colour list (`accents`), fonts and `buildTheme` |
| `lib/ui/art.dart` | `Backdrop`, `Grain`, `Grainy`, `Orb`, `MoodCloud`, `FaceBlob`, `moodColor`, `Pastel`, `Bold`, `boldGradient()`, `onTone()`, `Doodle`, `Stripes`, `DashedBox` |
| `lib/ui/kit.dart` | Every building block listed below |
| `lib/ui/emoji.dart` | Emoji faces: `Emoji`, `EmojiPainter`, `AvatarLook`, expressions, styles, shapes and colours |
| `lib/ui/scenes.dart` | First-run pictures: `Cluster`, `Spot`, `PopIn`, `Drift`, `IconTile`, `ArtChip`, `PhoneMock` |
| `lib/ui/anim.dart` | `Motion`, `FadeIn`, `Looping`, `Pulse`, `CountUp`, `Ring`, `Celebrate`, `Shake`, `Bump` |
| `lib/ui/brand.dart` | `Logo`, `Wordmark`, `Brand` |

## Colours

Read them with `context.c`:

| Name | Use |
| --- | --- |
| `bg` | Page colour under the glows |
| `surface` | Cards, rows, inputs |
| `glass` | Fill for floating glass things |
| `sunken`, `line`, `edge` | Tracks, dividers, card outlines |
| `ink`, `muted`, `faint` | Main text, secondary text, hints and chevrons |
| `accent`, `secondary`, `glow` | The theme colour, its partner shade, and the mix of the two |
| `gradient`, `wash`, `tint` | The theme gradient, a very light wash for tinted panels, a light tint for icon tiles |
| `lift` | The soft card shadow |
| `ok`, `warn`, `bad` | Success, warning, delete and errors |

Text is Plus Jakarta Sans from `context.tt`. `Fonts.display(size:, color:)` gives Instrument Serif for big expressive lines.

## Building blocks

**Pages**
- `TabScreen(title, kicker, subtitle, actions, top, fab, leading, onRefresh, children)`: the main tabs. A small `kicker` line, a bold heading, round buttons on the right, an optional `top` (usually `Segments`) and the content, which rises in card by card. `onRefresh` adds the beating-heart pull to refresh.
- `AppPage(title, intro, actions, children | child, bottom)`: every screen opened on top.
- `showSheet(context, title:, subtitle:, builder:)`: forms and pickers.

**Content**
- `Panel`: the standard card. `AccentPanel`: a solid gradient card for rare highlights.
- `Section(title, subtitle, action, onAction, child)`: a group with a small uppercase label and an optional link.
- `RowGroup([RowItem, ...])`, `ToggleRow`.
- `IconSquare(icon, color, size, solid, rainbow)`: an icon tile in the theme tint; `solid` gives the grainy gradient tile; `rainbow` gives each icon its own colour (used on the notes categories grid).
- `PersonAvatar(me:)`: the person's photo if they set one, otherwise their emoji face.
- `Emoji(look:, size:, onTap:)`: an animated emoji face.
- `ProgressBar`, `Ring`, `CountUp`, `TagLabel`, `EmptyState`, `Callout`.

**Input**
- `PrimaryButton` (the grainy gradient pill; `dark: true` for the black first-run pill), `SecondaryButton`, `QuietButton`, `RoundButton` (always with a `tooltip`), `AddButton`.
- `InputField`, `PickRow`, `Segments`, `Pill`, `ChoicePills`.

## Spacing and sizes

- Page side padding is `pagePad` (20). Cards are 14 apart on Home. Sections start 26 below the card above.
- Tab pages leave room for the bottom bar with `navGap(context)`.
- Wide screens (900 and up) show a side rail instead of the bottom bar.
- Touch targets are at least 44 high. Icon-only buttons always have a tooltip.

## Words

- Sentence case everywhere. Short sentences. No jargon.
- Name things by what they do.
- Empty states say what goes there and give the button to add the first one.
- Never guess pronouns for the partner: use their name or "they".
- Ourly never handles money: Care opens the shop's own app or website.
