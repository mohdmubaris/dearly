import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../core/dates.dart';
import '../core/hints.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../services/geo.dart';
import '../ui/anim.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import 'care.dart';
import 'bucket.dart' show Confetti;
import 'distance.dart';
import 'dreams.dart';
import 'games/doodle.dart';
import 'games/quiz.dart';
import 'moments.dart';
import 'music.dart';
import 'notes.dart';
import 'settings.dart';
import 'touch.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final cloud = context.watch<Cloud>();
    final store = context.watch<Store>();
    final c = context.c;
    final wide = context.wide;

    final notices = <Widget>[
      if (cloud.state == SyncState.error && cloud.lastError != null)
        Callout(icon: Icons.cloud_off_rounded, title: 'Not synced yet. Tap to try again', body: cloud.lastError, color: c.muted, onTap: cloud.sync),
      for (final a in cloud.announcements)
        Callout(
          icon: a.level == 'warning'
              ? Icons.warning_amber_rounded
              : a.level == 'success'
              ? Icons.celebration_rounded
              : Icons.campaign_rounded,
          title: a.title,
          body: a.body,
          color: a.level == 'warning' ? c.warn : (a.level == 'success' ? c.ok : c.accent),
          onClose: () => cloud.dismiss(a),
        ),
    ];

    final notes = context.feature('notes');
    final taps = context.feature('taps');
    final moods = context.feature('moods');
    final ask = context.feature('question') ? const _Question() : const _DoYouKnow();
    final first = store.myFirst;
    const gap = SizedBox(height: 14);
    const dreams = Padding(padding: EdgeInsets.only(top: 26), child: DreamsCard());

    final alerts = <Widget>[...notices, const CareCard(), const MyCareStatusCard()];
    final left = <Widget>[
      if (moods) ...[const _Mood(), gap],
      const _Days(),
      if (taps) ...[gap, const _LoveTaps()],
      gap,
      ask,
      if (notes) const _Pinned(),
      const _Drawing(),
      const _Appreciation(),
    ];
    final right = <Widget>[const ListenRequestCard(), const _NextDay(), const _ForYou(), const _OnThisDay(), dreams, const _Apart(), const _Soon()];
    final phone = <Widget>[
      if (moods) ...[const _Mood(), gap],
      const _Days(),
      if (taps) ...[gap, const _LoveTaps()],
      gap,
      const ListenRequestCard(),
      const _NextDay(),
      gap,
      ask,
      const _ForYou(),
      if (notes) const _Pinned(),
      const _Drawing(),
      const _OnThisDay(),
      const _Appreciation(),
      dreams,
      const _Apart(),
      const _Soon(),
    ];

    return TabScreen(
      maxWidth: wide ? 1080 : 760,
      onRefresh: cloud.sync,
      kicker: greeting(),
      title: first.isEmpty ? 'Welcome' : first,
      actions: [
        if (notes) RoundButton(icon: Icons.mail_rounded, size: 44, tooltip: 'Love notes', onTap: () => open(context, const NotesScreen())),
        if (!wide)
          Tooltip(
            message: 'Settings',
            child: Semantics(
              button: true,
              label: 'Settings',
              child: Pressable(onTap: () => open(context, const SettingsScreen()), radius: 99, child: const PersonAvatar(me: true, size: 44)),
            ),
          ),
      ],
      children: [
        ...alerts,
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: left),
              ),
              const SizedBox(width: 18),
              Expanded(
                flex: 5,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: right),
              ),
            ],
          )
        else
          ...phone,
      ],
    );
  }
}

class _Days extends StatelessWidget {
  const _Days();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final since = store.since;
    final days = store.daysTogether;
    final ink = onTone(c, Bold.purple);
    Widget corner(IconData icon) => Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ink.withValues(alpha: 0.35), width: 1.5),
      ),
      child: Icon(icon, color: ink, size: 20),
    );
    Widget card({required String label, required VoidCallback onTap, required List<Widget> children}) => Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        radius: 30,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 16, 20),
          decoration: BoxDecoration(gradient: boldGradient(c, Bold.purple), borderRadius: BorderRadius.circular(30)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      ),
    );

    if (days == null || since == null) {
      return card(
        label: 'Add the date you got together',
        onTap: () async {
          final picked = await pickDate(context, last: DateTime.now());
          if (picked != null) store.since = picked;
        },
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Days together',
                  style: context.tt.labelLarge?.copyWith(color: ink.withValues(alpha: 0.75), fontWeight: FontWeight.w600),
                ),
              ),
              corner(Icons.add_rounded),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'When did you get together?',
            style: context.tt.headlineSmall?.copyWith(color: ink, fontWeight: FontWeight.w700, letterSpacing: -0.6, height: 1.15),
          ),
          const SizedBox(height: 4),
          Text('Add the date to count your days', style: context.tt.bodyMedium?.copyWith(color: ink.withValues(alpha: 0.72))),
        ],
      );
    }

    final next = nextYearly(since);
    var last = DateTime(next.year - 1, next.month, next.day);
    if (last.isBefore(since)) last = dayOf(since);
    final years = next.year - since.year;
    final left = daysBetween(today, next);
    final span = daysBetween(last, next);
    final progress = left == 0 ? 1.0 : (span <= 0 ? 0.0 : 1 - left / span);
    final nth = _nth(years);
    final note = left == 0
        ? 'Happy $nth anniversary'
        : left == 1
        ? 'Your $nth anniversary is tomorrow'
        : '$left days to your $nth anniversary';

    return card(
      label: '$days ${days == 1 ? 'day' : 'days'} together. $note',
      onTap: () => context.read<Nav>().go(Nav.moments, section: 0),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                days == 1 ? 'Day together' : 'Days together',
                style: context.tt.labelLarge?.copyWith(color: ink.withValues(alpha: 0.75), fontWeight: FontWeight.w600),
              ),
            ),
            corner(Icons.arrow_outward_rounded),
          ],
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: CountUp(
            value: days,
            style: context.tt.displayMedium?.copyWith(fontSize: 60, fontWeight: FontWeight.w700, letterSpacing: -3, height: 1.05, color: ink),
          ),
        ),
        Text(
          'Since ${longDate(since)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.tt.bodyMedium?.copyWith(color: ink.withValues(alpha: 0.72)),
        ),
        if (years > 0) ...[
          const SizedBox(height: 16),
          ProgressBar(value: progress, color: ink, stripe: ink.withValues(alpha: 0.2), height: 14),
          const SizedBox(height: 8),
          Text(
            note,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.tt.labelLarge?.copyWith(color: ink, fontWeight: FontWeight.w600),
          ),
        ],
      ],
    );
  }
}

String _nth(int n) {
  final tail = n % 100;
  if (tail >= 11 && tail <= 13) return '${n}th';
  return switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  };
}

class _LoveTaps extends StatelessWidget {
  const _LoveTaps();

  static String _article(String label) => label == 'Thinking of you' ? 'a thought' : 'a ${label.toLowerCase()}';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final name = store.partnerFirst;
    Item? received;
    for (final p in store.recentPings(limit: 12)) {
      if (!store.isMine(p)) {
        received = p;
        break;
      }
    }
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Send some love', style: context.tt.titleMedium),
          const SizedBox(height: 14),
          Row(
            children: [
              for (final ping in pings)
                Expanded(
                  child: Builder(
                    builder: (button) => Semantics(
                      button: true,
                      label: 'Send ${ping.label.toLowerCase()} to $name',
                      excludeSemantics: true,
                      child: Pressable(
                        radius: 20,
                        onTap: () {
                          store.sendPing(ping.id);
                          Haptic.success();
                          Celebrate.hearts(button, origin: Celebrate.centerOf(button), icon: ping.icon);
                          toast(context, '${ping.label} sent to $name');
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconSquare(ping.icon, size: 54),
                            const SizedBox(height: 7),
                            Text(
                              ping.hint.isEmpty ? ping.label : ping.hint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: context.tt.labelSmall?.copyWith(color: c.muted, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (!store.solo) ...[
            const SizedBox(height: 12),
            Pressable(
              radius: 16,
              onTap: () => showTouchSheet(context),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.line),
                ),
                child: Row(
                  children: [
                    Icon(Icons.vibration_rounded, size: 18, color: c.accent),
                    const SizedBox(width: 10),
                    Expanded(child: Text('Send a touch', style: context.tt.labelLarge)),
                    Icon(Icons.chevron_right_rounded, size: 18, color: c.faint),
                  ],
                ),
              ),
            ),
          ],
          if (received != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(color: c.tint, borderRadius: BorderRadius.circular(14)),
              child: Row(
                children: [
                  Icon(choiceOf(pings, received.type).icon, size: 17, color: c.accent),
                  const SizedBox(width: 9),
                  Expanded(child: Text('$name sent ${_article(choiceOf(pings, received.type).label)}', style: context.tt.labelMedium)),
                  Text(ago(received.createdAt), style: context.tt.bodySmall),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NextDay extends StatelessWidget {
  const _NextDay();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final next = store.nextDay;
    final nav = context.read<Nav>();
    if (next == null) {
      return Panel(
        onTap: () => nav.go(Nav.days, section: 0),
        child: Row(
          children: [
            const IconSquare(Icons.event_rounded, size: 46),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Add a special day', style: context.tt.titleMedium),
                  Text('Birthdays, anniversaries, firsts', style: context.tt.bodySmall),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.faint),
          ],
        ),
      );
    }
    final left = next.daysLeft;
    final gifts = store.facts(aboutPartner: true, category: 'gifts').length;
    final giftTime = gifts > 0 && left <= 14 && (next.type == 'birthday' || next.type == 'anniversary');
    return Panel(
      onTap: () => nav.go(Nav.days, section: 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Ring(
                progress: 1 - (left / 365).clamp(0.0, 1.0),
                size: 74,
                stroke: 7,
                child: left == 0
                    ? _PartyOnce(
                        id: next.key,
                        child: Pulse(child: Icon(Icons.celebration_rounded, color: c.accent, size: 28)),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('$left', style: context.tt.titleLarge?.copyWith(fontSize: 22, height: 1)),
                          Text(left == 1 ? 'day' : 'days', style: context.tt.bodySmall?.copyWith(fontSize: 11)),
                        ],
                      ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Next special day', style: context.tt.bodySmall),
                    const SizedBox(height: 2),
                    Text(next.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium),
                    const SizedBox(height: 2),
                    Text('${weekday(next.date)}, ${longDate(next.date)}', style: context.tt.bodySmall),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: c.faint),
            ],
          ),
          if (giftTime) ...[
            const SizedBox(height: 12),
            Pressable(
              radius: 14,
              onTap: () => nav.go(Nav.partner, focus: 'gifts'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(color: c.tint, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  children: [
                    Icon(Icons.card_giftcard_rounded, size: 17, color: c.accent),
                    const SizedBox(width: 9),
                    Expanded(child: Text('You saved $gifts gift ${gifts == 1 ? 'idea' : 'ideas'}. Only you can see them.', style: context.tt.labelMedium)),
                    Icon(Icons.chevron_right_rounded, size: 18, color: c.faint),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

int questionStreak(Store store) {
  if (store.solo) return 0;
  var day = today;
  bool both(DateTime d) => store.answerOf(store.me, d) != null && store.answerOf(store.partnerId, d) != null;
  if (!both(day)) day = addDays(day, -1);
  var streak = 0;
  while (streak < 400 && both(day)) {
    streak++;
    day = addDays(day, -1);
  }
  return streak;
}

class _Question extends StatefulWidget {
  const _Question();

  @override
  State<_Question> createState() => _QuestionState();
}

class _QuestionState extends State<_Question> {
  final _text = TextEditingController();
  bool _editing = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save(Store store) {
    final value = _text.text.trim();
    if (value.isEmpty) return;
    store.answer(value);
    setState(() => _editing = false);
    Haptic.success();
    FocusScope.of(context).unfocus();
  }

  Widget _bubble(BuildContext context, {required bool me, required String text}) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PersonAvatar(me: me, size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: me ? c.tint : c.sunken,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.line),
              ),
              child: Text(text, style: context.tt.bodyMedium),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final now = DateTime.now();
    final mine = store.answerOf(store.me, now);
    final theirs = store.answerOf(store.partnerId, now);
    final name = store.partnerFirst;
    final streak = questionStreak(store);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 17, color: c.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Today\'s question', style: context.tt.labelMedium?.copyWith(color: c.accent)),
              ),
              if (streak >= 2)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(gradient: c.gradient, borderRadius: BorderRadius.circular(99)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.local_fire_department_rounded, size: 14, color: Colors.white),
                      const SizedBox(width: 4),
                      Text('$streak days in a row', style: context.tt.labelSmall?.copyWith(color: Colors.white)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(store.questionFor(now), style: Fonts.display(size: 28, color: c.ink, height: 1.16)),
          if (mine == null || _editing) ...[
            const SizedBox(height: 14),
            InputField(controller: _text, hint: 'Your answer', maxLines: 3, minLines: 1, action: TextInputAction.done, onSubmitted: (_) => _save(store)),
            const SizedBox(height: 12),
            Row(
              children: [
                if (theirs != null && mine == null)
                  Expanded(child: Text('$name answered. Yours unlocks it.', style: context.tt.bodySmall))
                else if (mine == null && streak >= 1)
                  Expanded(child: Text('Answer to keep your streak going.', style: context.tt.bodySmall))
                else
                  const Spacer(),
                const SizedBox(width: 10),
                PrimaryButton(label: 'Answer', onPressed: () => _save(store), expand: false, height: 46),
              ],
            ),
          ] else ...[
            Pressable(
              radius: 16,
              onTap: () => setState(() {
                _text.text = mine.text;
                _editing = true;
              }),
              child: _bubble(context, me: true, text: mine.text),
            ),
            if (theirs != null)
              _bubble(context, me: false, text: theirs.text)
            else
              Padding(
                padding: const EdgeInsets.only(top: 12, left: 4),
                child: Text(store.paired ? 'Waiting for $name' : 'Ask $name tonight', style: context.tt.bodySmall),
              ),
          ],
        ],
      ),
    );
  }
}

class _DoYouKnow extends StatefulWidget {
  const _DoYouKnow();

  @override
  State<_DoYouKnow> createState() => _DoYouKnowState();
}

class _DoYouKnowState extends State<_DoYouKnow> {
  static const _asks = {
    'sizes': 'What is {n}\'s ring size?',
    'food': 'What is {n}\'s favourite dish?',
    'flowers': 'Which flowers does {n} love?',
    'colors': 'What is {n}\'s favourite colour?',
    'allergies': 'Is {n} allergic to anything?',
    'drinks': 'How does {n} take their coffee?',
    'gifts': 'What would {n} love as a gift?',
    'dislikes': 'What does {n} not like?',
    'love': 'What is {n}\'s love language?',
    'style': 'Which dress colour suits {n}?',
    'music': 'Which song does {n} love?',
    'movies': 'Which film or show does {n} love?',
    'places': 'Where does {n} love to go?',
    'little': 'What little thing is so {n}?',
  };

  final _text = TextEditingController();
  int _skip = 0;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save(Store store, String category) {
    final value = _text.text.trim();
    if (value.isEmpty) return;
    store.add(Kind.fact, {'category': category, 'text': value}, onlyMe: category == 'gifts');
    _text.clear();
    FocusScope.of(context).unfocus();
    Haptic.success();
    toast(context, 'Saved under ${choiceOf(factCategories, category).label}');
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final name = store.partnerFirst;
    final missing = [
      for (final key in _asks.keys)
        if (store.facts(aboutPartner: true, category: key).isEmpty) key,
    ];
    final known = _asks.length - missing.length;
    final header = [
      Row(
        children: [
          Expanded(
            child: Text('Do you know?', style: context.tt.labelLarge?.copyWith(color: context.c.muted)),
          ),
          Text('$known of ${_asks.length}', style: context.tt.labelMedium?.copyWith(color: context.c.muted)),
        ],
      ),
      const SizedBox(height: 10),
      ProgressBar(value: known / _asks.length),
    ];

    if (missing.isEmpty) {
      return Panel(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...header,
            const SizedBox(height: 14),
            Text('You know the basics about $name', style: context.tt.headlineSmall),
            const SizedBox(height: 4),
            Text('Keep adding the little things, then see how much you remember.', style: context.tt.bodySmall),
            if (context.feature('games')) ...[
              const SizedBox(height: 14),
              PrimaryButton(
                label: 'Test yourself',
                icon: Icons.psychology_outlined,
                expand: false,
                height: 44,
                onPressed: () => open(context, const QuizScreen()),
              ),
            ],
          ],
        ),
      );
    }

    final category = missing[_skip % missing.length];
    final choice = choiceOf(factCategories, category);
    return Panel(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...header,
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: Motion.medium,
            child: Text(_asks[category]!.replaceAll('{n}', name), key: ValueKey(category), style: context.tt.headlineSmall),
          ),
          const SizedBox(height: 4),
          Text('Answer it and it is saved to $name\'s notebook.', style: context.tt.bodySmall),
          const SizedBox(height: 12),
          InputField(
            controller: _text,
            hint: choice.hint.isEmpty ? 'Your answer' : 'For example: ${choice.hint}',
            action: TextInputAction.done,
            onSubmitted: (_) => _save(store, category),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (missing.length > 1)
                QuietButton(
                  label: 'Ask something else',
                  onPressed: () => setState(() {
                    _skip++;
                    _text.clear();
                  }),
                ),
              const Spacer(),
              PrimaryButton(label: 'Save', expand: false, height: 44, onPressed: () => _save(store, category)),
            ],
          ),
        ],
      ),
    );
  }
}

void followHint(BuildContext context, Hint hint) {
  final nav = context.read<Nav>();
  final store = context.read<Store>();
  switch (hint.go) {
    case HintGo.partner:
      nav.go(Nav.partner, focus: hint.arg);
    case HintGo.days:
      nav.go(Nav.days, section: 0);
    case HintGo.moments:
      nav.go(Nav.moments, section: 0);
    case HintGo.bucket:
      openDreams(context);
    case HintGo.play:
      nav.go(Nav.play);
    case HintGo.notes:
      open(context, const NotesScreen());
    case HintGo.distance:
      open(context, const DistanceScreen());
    case HintGo.since:
      pickDate(context, last: DateTime.now()).then((picked) {
        if (picked != null) store.since = picked;
      });
  }
}

class _ForYou extends StatelessWidget {
  const _ForYou();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final games = context.feature('games') && context.feature('duo');
    final distance = context.feature('distance');
    final notes = context.feature('notes');
    final hints = [
      for (final h in hintsFor(store, asks: context.feature('question')))
        if ((h.go != HintGo.play || games) && (h.go != HintGo.distance || distance) && (h.go != HintGo.notes || notes)) h,
    ].take(3).toList();
    if (hints.isEmpty) return const SizedBox.shrink();
    return Section(
      title: 'For you',
      child: Column(
        children: [
          for (var i = 0; i < hints.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
              child: Panel(
                padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                onTap: () => followHint(context, hints[i]),
                child: Row(
                  children: [
                    IconSquare(hints[i].icon, size: 42),
                    const SizedBox(width: 14),
                    Expanded(child: Text(hints[i].text, style: context.tt.titleSmall?.copyWith(fontSize: 15))),
                    const SizedBox(width: 6),
                    Icon(Icons.chevron_right_rounded, color: c.faint),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Mood extends StatelessWidget {
  const _Mood();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final now = DateTime.now();
    final mine = store.moodOf(store.me);
    final theirs = store.moodOf(store.partnerId);
    final me = mine != null && daysBetween(mine.createdAt, now) == 0 ? mine.s('mood') : null;
    final them = theirs != null && daysBetween(theirs.createdAt, now) <= 1 ? theirs.s('mood') : null;
    final name = store.partnerFirst;
    String word(String id) => choiceOf(moods, id).label.toLowerCase();

    final spots = <(Alignment, String?, String, double)>[
      if (me != null)
        (const Alignment(-0.7, 0.2), 'You', word(me), 46)
      else ...[
        (const Alignment(-0.6, 0.15), null, 'happy', 46),
        (const Alignment(0.5, 0.62), null, 'loved', 24),
      ],
      if (them != null) (const Alignment(0.85, -0.42), name, word(them), 27) else if (me == null) (const Alignment(0.8, -0.4), null, 'calm', 28),
    ];
    final label = [if (me != null) 'You feel ${word(me)}.', if (them != null) '$name ${moodPhrase(them)}.'].join(' ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: label.isEmpty ? null : label,
          excludeSemantics: true,
          child: SizedBox(
            height: 220,
            child: MoodCloud(
              colors: [
                me == null ? c.accent : moodColor(me),
                them == null ? c.shift(-60, lightness: 0.72, saturation: 0.7) : moodColor(them),
                c.shift(32, lightness: 0.74, saturation: 0.8),
                c.shift(-120, lightness: 0.78, saturation: 0.6),
              ],
              child: Stack(
                children: [
                  for (final (at, who, text, size) in spots)
                    Bump(
                      trigger: who == null ? null : (who == 'You' ? mine?.id : theirs?.id),
                      child: Align(
                        alignment: at,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: at.x > 0 ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                            children: [
                              if (who != null)
                                Text(
                                  who,
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13, fontWeight: FontWeight.w500),
                                ),
                              Text(
                                text,
                                maxLines: 1,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: who == null && me == null ? 0.88 : 1),
                                  fontSize: size,
                                  height: 1.05,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -size * 0.03,
                                  shadows: [Shadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 18, offset: const Offset(0, 2))],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        const Panel(padding: EdgeInsets.fromLTRB(12, 14, 12, 16), child: _MoodGrid()),
        if (!store.solo) ...[
          const SizedBox(height: 10),
          Pressable(
            radius: 18,
            onTap: () => open(context, const CareScreen()),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.edge),
              ),
              child: Row(
                children: [
                  const IconSquare(Icons.volunteer_activism_rounded, size: 34),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Not feeling great?', style: context.tt.titleSmall),
                        Text('Tell $name what would help', style: context.tt.bodySmall),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.faint),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MoodGrid extends StatelessWidget {
  const _MoodGrid();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final mine = store.moodOf(store.me);
    final theirs = store.moodOf(store.partnerId);
    final current = mine != null && daysBetween(mine.createdAt, DateTime.now()) == 0 ? mine.s('mood') : null;
    final name = store.partnerFirst;
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final cell = box.maxWidth / 4;
            return Wrap(
              children: [
                for (final m in moods)
                  SizedBox(
                    width: cell,
                    child: Semantics(
                      button: true,
                      selected: m.id == current,
                      label: 'Mood: ${m.label}',
                      excludeSemantics: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          Haptic.light();
                          store.setMood(m.id);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            children: [
                              AnimatedContainer(
                                duration: Motion.fast,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: m.id == current ? c.accent : Colors.transparent, width: 2.5),
                                ),
                                child: AnimatedScale(
                                  duration: Motion.fast,
                                  scale: current == null || m.id == current ? 1 : 0.86,
                                  child: FaceBlob(m.id, size: 50),
                                ),
                              ),
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  m.label,
                                  maxLines: 1,
                                  style: context.tt.labelMedium?.copyWith(
                                    color: m.id == current ? c.ink : c.muted,
                                    fontWeight: m.id == current ? FontWeight.w600 : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        if (theirs != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FaceBlob(theirs.s('mood'), size: 26),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '$name ${moodPhrase(theirs.s('mood'))}, ${ago(theirs.createdAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.labelMedium,
                ),
              ),
            ],
          )
        else
          Text('Pick one. $name will see it.', style: context.tt.bodySmall),
      ],
    );
  }
}

class _Pinned extends StatelessWidget {
  const _Pinned();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final note = store.pinnedNote;
    if (note == null) return const SizedBox.shrink();
    final mine = store.isMine(note);
    return Section(
      title: 'Pinned love note',
      action: 'All notes',
      onAction: () => open(context, const NotesScreen()),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Bump(
          trigger: note.id,
          wobble: true,
          child: Transform.rotate(
            angle: -0.028,
            child: Semantics(
              button: true,
              label: 'Pinned love note from ${mine ? 'you' : store.nameOf(note.author)}: ${note.text}',
              excludeSemantics: true,
              child: Pressable(
                radius: 28,
                onTap: () => open(context, const NotesScreen()),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 18, 16, 16),
                  decoration: BoxDecoration(
                    color: pastel(c, Pastel.lilac),
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: c.dark ? null : [BoxShadow(color: const Color(0xFF7B4FB0).withValues(alpha: 0.16), blurRadius: 30, offset: const Offset(0, 14))],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              note.text,
                              style: context.tt.titleLarge?.copyWith(fontSize: 21, height: 1.3, fontWeight: FontWeight.w600, letterSpacing: -0.4),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: c.dark ? Colors.white.withValues(alpha: 0.12) : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: c.dark ? 0.1 : 0.6),
                                width: 4,
                                strokeAlign: BorderSide.strokeAlignOutside,
                              ),
                            ),
                            child: Icon(Icons.favorite_rounded, size: 20, color: c.accent),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Flexible(
                            child: Container(
                              height: 36,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: c.dark ? Colors.white.withValues(alpha: 0.1) : Colors.white,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.schedule_rounded, size: 15, color: c.ink),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      '${mine ? 'From you' : 'From ${store.nameOf(note.author)}'}, ${ago(note.createdAt)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.tt.labelMedium?.copyWith(color: c.ink, fontWeight: FontWeight.w500),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const SizedBox(
                            width: 54,
                            height: 32,
                            child: Stack(
                              children: [
                                Positioned(left: 0, child: PersonAvatar(me: true, size: 32)),
                                Positioned(right: 0, child: PersonAvatar(me: false, size: 32)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Drawing extends StatelessWidget {
  const _Drawing();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final doodle = store.latestDoodle;
    if (!context.feature('doodles') || doodle == null || store.isMine(doodle) || DateTime.now().difference(doodle.createdAt).inDays > 3) {
      return const SizedBox.shrink();
    }
    return Section(
      title: '${store.partnerFirst} drew this for you',
      action: 'Draw back',
      onAction: () => open(context, const DoodleScreen()),
      child: Panel(
        padding: const EdgeInsets.all(8),
        onTap: () => open(context, const DoodleScreen()),
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: DoodleView(item: doodle),
          ),
        ),
      ),
    );
  }
}

class _OnThisDay extends StatelessWidget {
  const _OnThisDay();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final now = today;
    Item? found;
    for (final m in store.moments()) {
      final d = m.date ?? m.createdAt;
      if (d.month == now.month && d.day == now.day && d.year < now.year) {
        found = m;
        break;
      }
    }
    if (found == null) return const SizedBox.shrink();
    final memory = found;
    final years = now.year - (memory.date ?? memory.createdAt).year;
    final photo = memory.photos.isEmpty ? null : memory.photos.first;
    return Section(
      title: 'On this day',
      child: Panel(
        padding: EdgeInsets.zero,
        onTap: () => open(context, MomentPage(id: memory.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (photo != null)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: AspectRatio(aspectRatio: 16 / 9, child: Photo(photo)),
              )
            else
              Container(
                height: 96,
                decoration: BoxDecoration(
                  gradient: c.wash,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Center(child: Icon(Icons.photo_library_rounded, color: c.accent, size: 34)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(years == 1 ? 'One year ago today' : '$years years ago today', style: context.tt.labelMedium?.copyWith(color: c.accent)),
                        const SizedBox(height: 2),
                        Text(memory.title.isEmpty ? 'A memory' : memory.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.faint),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

DateTime weekStart([DateTime? at]) {
  final d = dayOf(at ?? DateTime.now());
  return addDays(d, -(d.weekday - 1));
}

class _Appreciation extends StatefulWidget {
  const _Appreciation();

  @override
  State<_Appreciation> createState() => _AppreciationState();
}

class _AppreciationState extends State<_Appreciation> {
  final _text = TextEditingController();
  bool _editing = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Item? _of(Store store, bool me, String week) {
    for (final a in store.all(Kind.appreciation)) {
      if (a.s('week') == week && store.isMine(a) == me) return a;
    }
    return null;
  }

  void _save(Store store, String week, Item? mine) {
    final value = _text.text.trim();
    if (value.isEmpty) return;
    if (mine == null) {
      store.add(Kind.appreciation, {'week': week, 'text': value});
    } else {
      store.update(mine, {'text': value});
    }
    _text.clear();
    setState(() => _editing = false);
    FocusScope.of(context).unfocus();
    Haptic.success();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    if (store.solo) return const SizedBox.shrink();
    final name = store.partnerFirst;
    final now = DateTime.now();
    final week = isoDay(weekStart(now));
    final mine = _of(store, true, week);
    final theirs = _of(store, false, week);
    final reveal = now.weekday == DateTime.sunday;
    final daysLeft = DateTime.sunday - now.weekday;

    Widget line(bool me, String text) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PersonAvatar(me: me, size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(me ? 'You loved' : '$name loved', style: context.tt.labelSmall?.copyWith(color: c.muted)),
                const SizedBox(height: 2),
                Text(text, style: Fonts.display(size: 21, color: c.ink, height: 1.2)),
              ],
            ),
          ),
        ],
      ),
    );

    final writing = mine == null || _editing;
    return Section(
      title: 'This week I loved',
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconSquare(Icons.favorite_rounded, size: 40, solid: reveal && mine != null && theirs != null),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    reveal
                        ? (mine != null && theirs != null ? 'Revealed. Read what you both wrote.' : 'Sunday is reveal day.')
                        : 'Write one thing you loved about $name this week. You both see them on Sunday.',
                    style: context.tt.bodySmall,
                  ),
                ),
              ],
            ),
            if (writing) ...[
              const SizedBox(height: 12),
              InputField(
                controller: _text,
                hint: 'This week I loved how you...',
                maxLines: 3,
                minLines: 1,
                action: TextInputAction.done,
                onSubmitted: (_) => _save(store, week, mine),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: PrimaryButton(label: 'Save', expand: false, height: 44, onPressed: () => _save(store, week, mine)),
              ),
            ] else if (reveal) ...[
              line(true, mine.text),
              if (theirs != null)
                line(false, theirs.text)
              else
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text('$name has not written theirs yet.', style: context.tt.bodySmall),
                ),
            ] else ...[
              const SizedBox(height: 12),
              Pressable(
                radius: 14,
                onTap: () => setState(() {
                  _text.text = mine.text;
                  _editing = true;
                }),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: c.tint, borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    children: [
                      Icon(Icons.lock_clock_rounded, size: 18, color: c.accent),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          ['Saved. Opens ${daysLeft == 1 ? 'tomorrow' : 'in $daysLeft days'}.', if (theirs != null) '$name wrote theirs too.'].join(' '),
                          style: context.tt.labelMedium,
                        ),
                      ),
                      Text('Edit', style: context.tt.labelMedium?.copyWith(color: c.accent)),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Apart extends StatelessWidget {
  const _Apart();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final me = store.profile;
    final them = store.partnerProfile;
    if (!context.feature('distance') || !me.hasLocation || them == null || !them.hasLocation) {
      return const SizedBox.shrink();
    }
    final km = Geo.km(LatLng(me.lat!, me.lng!), LatLng(them.lat!, them.lng!));
    if (km < 30) return const SizedBox.shrink();
    final theirTime = partnerClock(store);
    Widget side(String city, String time, CrossAxisAlignment align) => Column(
      crossAxisAlignment: align,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(time, style: context.tt.titleLarge?.copyWith(fontSize: 21)),
        Text(city, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
      ],
    );
    return Section(
      title: 'Far apart',
      child: Panel(
        onTap: () => open(context, const DistanceScreen()),
        child: Row(
          children: [
            Expanded(child: side(me.s('city'), clock(DateTime.now()), CrossAxisAlignment.start)),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Looping(
                  duration: const Duration(seconds: 3),
                  builder: (context, t, child) => Transform.translate(offset: Offset(0, -3 * (1 - (2 * t - 1).abs())), child: child),
                  child: Icon(Icons.flight_rounded, color: c.accent, size: 22),
                ),
                const SizedBox(height: 4),
                Text('${groupDigits(km.round())} km', style: context.tt.labelSmall?.copyWith(color: c.muted)),
              ],
            ),
            Expanded(child: side(them.s('city'), theirTime == null ? '--:--' : clock(theirTime), CrossAxisAlignment.end)),
          ],
        ),
      ),
    );
  }
}

class _Soon extends StatelessWidget {
  const _Soon();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final list = store.reminders().take(3).toList();
    if (list.isEmpty) return const SizedBox.shrink();
    final nav = context.read<Nav>();
    return Section(
      title: 'Reminders',
      action: 'See all',
      onAction: () => nav.go(Nav.days, section: 1),
      child: RowGroup(
        indent: 58,
        children: [
          for (final r in list)
            RowItem(
              title: r.title,
              subtitle: r.date == null ? null : dateTimeLabel(r.date!),
              leading: Pressable(
                radius: 99,
                onTap: () {
                  store.completeReminder(r);
                  Haptic.success();
                },
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: c.accent, width: 2),
                  ),
                ),
              ),
              trailing: r.isPrivate ? Icon(Icons.lock_rounded, size: 16, color: c.faint) : null,
              onTap: () => nav.go(Nav.days, section: 1),
            ),
        ],
      ),
    );
  }
}

class _PartyOnce extends StatefulWidget {
  const _PartyOnce({required this.id, required this.child});

  final String id;
  final Widget child;

  @override
  State<_PartyOnce> createState() => _PartyOnceState();
}

class _PartyOnceState extends State<_PartyOnce> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final store = context.read<Store>();
      final key = 'party:${widget.id}:${isoDay(today)}';
      if (store.device(key) == true) return;
      store.setDevice(key, true);
      Haptic.success();
      Confetti.burst(context, origin: Celebrate.centerOf(context), count: 60);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
