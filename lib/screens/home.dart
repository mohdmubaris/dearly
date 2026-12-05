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
import '../ui/glass.dart';
import '../ui/motion.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';
import 'distance.dart';
import 'games/doodle.dart';
import 'notes.dart';
import 'settings.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cloud = context.watch<Cloud>();
    final d = context.d;
    final wide = context.wide;

    final notices = <Widget>[
      if (cloud.state == SyncState.error && cloud.lastError != null)
        Notice(
          icon: Icons.cloud_off_rounded,
          title: 'Not synced',
          body: cloud.lastError,
          color: d.muted,
          onTap: cloud.sync,
        ),
      for (final a in cloud.announcements)
        Notice(
          icon: a.level == 'warning'
              ? Icons.warning_amber_rounded
              : a.level == 'success'
              ? Icons.celebration_rounded
              : Icons.campaign_rounded,
          title: a.title,
          body: a.body,
          color: a.level == 'warning' ? d.warn : (a.level == 'success' ? d.ok : d.primary),
          onClose: () => cloud.dismiss(a),
        ),
    ];

    const gap = SizedBox(height: 14);
    final left = <Widget>[
      const _Hero(),
      gap,
      const _LoveTaps(),
      gap,
      const _Question(),
      const _Pinned(),
      const _Drawing(),
    ];
    final right = <Widget>[
      const _NextDay(),
      gap,
      const _Moods(),
      const _Hints(),
      const _Apart(),
      const _Shortcuts(),
      const _Soon(),
    ];

    return TabPage(
      maxWidth: wide ? 1080 : 760,
      header: TabHeader(
        subtitle: greeting(),
        title: store.myFirst.isEmpty ? 'Welcome' : store.myFirst,
        actions: [
          IconBtn(icon: Icons.mail_rounded, tooltip: 'Love notes', onTap: () => open(context, const NotesScreen())),
          if (!wide)
            Tap(
              onTap: () => open(context, const SettingsScreen()),
              radius: 99,
              child: const PersonAvatar(me: true, size: 44),
            ),
        ],
      ),
      children: [
        ...notices,
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: Column(children: [for (var i = 0; i < left.length; i++) Entrance(index: i, child: left[i])])),
              const SizedBox(width: 18),
              Expanded(
                flex: 5,
                child: Column(children: [for (var i = 0; i < right.length; i++) Entrance(index: i + 1, child: right[i])]),
              ),
            ],
          )
        else ...[
          const Entrance(child: _Hero()),
          gap,
          const Entrance(index: 1, child: _LoveTaps()),
          gap,
          const Entrance(index: 2, child: _NextDay()),
          gap,
          const Entrance(index: 3, child: _Question()),
          gap,
          const Entrance(index: 4, child: _Moods()),
          const Entrance(index: 5, child: _Hints()),
          const _Pinned(),
          const _Drawing(),
          const _Apart(),
          const _Shortcuts(),
          const _Soon(),
        ],
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final since = store.since;
    final days = store.daysTogether;
    const white = Colors.white;

    return Glass(
      radius: 32,
      gradient: d.gradient,
      borderColor: Colors.white.withValues(alpha: 0.18),
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: Stack(
          children: [
            for (final (x, y, size, phase) in const [
              (-0.92, -0.7, 26.0, 0.0),
              (0.9, -0.82, 18.0, 0.3),
              (0.78, 0.6, 34.0, 0.55),
              (-0.8, 0.78, 16.0, 0.8),
            ])
              Positioned.fill(
                child: Align(
                  alignment: Alignment(x, y),
                  child: Floaty(
                    phase: phase,
                    distance: 8,
                    seconds: 5,
                    child: Icon(Icons.favorite_rounded, size: size, color: white.withValues(alpha: 0.16)),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
              child: Column(
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      PersonAvatar(me: true, size: 60),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Beat(child: Icon(Icons.favorite_rounded, color: white, size: 30)),
                      ),
                      PersonAvatar(me: false, size: 60),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${store.myFirst.isEmpty ? 'You' : store.myFirst} & ${store.partnerFirst}',
                    style: context.tt.titleMedium?.copyWith(color: white),
                  ),
                  const SizedBox(height: 4),
                  if (days != null && since != null) ...[
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: CountUp(value: days, style: Fonts.display(size: 92, color: white, height: 1.05)),
                    ),
                    Text(
                      days == 1 ? 'day together' : 'days together',
                      style: context.tt.titleSmall?.copyWith(color: white.withValues(alpha: 0.86)),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${together(since)} · since ${longDate(since)}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: white, fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 14),
                    Tap(
                      radius: 99,
                      onTap: () async {
                        final picked = await pickDate(context, last: DateTime.now());
                        if (picked != null) store.since = picked;
                      },
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(color: white, borderRadius: BorderRadius.circular(99)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.event_rounded, size: 19, color: d.primary),
                            const SizedBox(width: 8),
                            Text(
                              'Add the day you got together',
                              style: TextStyle(color: d.primary, fontWeight: FontWeight.w700, fontSize: 14.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoveTaps extends StatelessWidget {
  const _LoveTaps();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    Item? received;
    for (final p in store.recentPings(limit: 12)) {
      if (!store.isMine(p)) {
        received = p;
        break;
      }
    }
    return Glass(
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
                    builder: (button) => Tap(
                      radius: 20,
                      scale: 0.88,
                      onTap: () {
                        store.sendPing(ping.id);
                        Haptic.success();
                        Celebrate.hearts(button, origin: Celebrate.centerOf(button), icon: ping.icon);
                        toast(context, '${ping.label} sent to ${store.partnerFirst}');
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconBubble(ping.icon, size: 54),
                          const SizedBox(height: 7),
                          Text(
                            ping.hint.isEmpty ? ping.label : ping.hint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: context.tt.labelSmall?.copyWith(color: d.muted, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (received != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(color: d.tint, borderRadius: BorderRadius.circular(14)),
              child: Row(
                children: [
                  Icon(choiceOf(pings, received.type).icon, size: 17, color: d.primary),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      '${store.partnerFirst} sent ${_article(choiceOf(pings, received.type).label)}',
                      style: context.tt.labelMedium,
                    ),
                  ),
                  Text(ago(received.createdAt), style: context.tt.bodySmall),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _article(String label) => label == 'Thinking of you' ? 'a thought' : 'a ${label.toLowerCase()}';
}

class _Moods extends StatelessWidget {
  const _Moods();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final mine = store.moodOf(store.me);
    final theirs = store.moodOf(store.partnerId);
    final current = mine != null && daysBetween(mine.createdAt, DateTime.now()) == 0 ? mine.s('mood') : null;
    return Glass(
      padding: const EdgeInsets.fromLTRB(18, 18, 0, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('How are you today?', style: context.tt.titleMedium),
          const SizedBox(height: 12),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 18),
              itemCount: moods.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) => Pill(
                label: moods[i].label,
                icon: moods[i].icon,
                selected: moods[i].id == current,
                onTap: () => store.setMood(moods[i].id),
              ),
            ),
          ),
          if (theirs != null) ...[
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(right: 18),
              child: Row(
                children: [
                  const PersonAvatar(me: false, size: 30),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${store.partnerFirst} ${moodPhrase(theirs.s('mood'))}',
                      style: context.tt.labelMedium,
                    ),
                  ),
                  Text(ago(theirs.createdAt), style: context.tt.bodySmall),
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
    final d = context.d;
    final next = store.nextDay;
    if (next == null) {
      return Tile(
        title: 'Add a special day',
        subtitle: 'Birthdays, anniversaries, firsts',
        leading: const IconBubble(Icons.event_rounded),
        trailing: Icon(Icons.chevron_right_rounded, color: d.faint),
        onTap: () => context.read<Nav>().go(Nav.days, section: 0),
      );
    }
    final left = next.daysLeft;
    return Glass(
      onTap: () => context.read<Nav>().go(Nav.days, section: 0),
      child: Row(
        children: [
          Ring(
            progress: 1 - (left / 365).clamp(0.0, 1.0),
            size: 74,
            stroke: 7,
            child: left == 0
                ? Beat(child: Icon(Icons.celebration_rounded, color: d.primary, size: 28))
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
          Icon(Icons.chevron_right_rounded, color: d.faint),
        ],
      ),
    );
  }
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
  }

  Widget _bubble(BuildContext context, {required bool me, required String text}) => Padding(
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
              color: me ? context.d.tint : context.d.field,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.d.line),
            ),
            child: Text(text, style: context.tt.bodyMedium),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final now = DateTime.now();
    final mine = store.answerOf(store.me, now);
    final theirs = store.answerOf(store.partnerId, now);
    final name = store.partnerFirst;
    return Glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 17, color: d.primary),
              const SizedBox(width: 8),
              Text('Today\'s question', style: context.tt.labelMedium?.copyWith(color: d.primary)),
            ],
          ),
          const SizedBox(height: 10),
          Text(store.questionFor(now), style: Fonts.display(size: 27, color: d.ink, height: 1.18)),
          if (mine == null || _editing) ...[
            const SizedBox(height: 14),
            AppField(
              controller: _text,
              hint: 'Your answer',
              maxLines: 3,
              minLines: 1,
              action: TextInputAction.done,
              onSubmitted: (_) => _save(store),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (theirs != null && mine == null)
                  Expanded(
                    child: Text('$name answered. Yours unlocks it.', style: context.tt.bodySmall),
                  )
                else
                  const Spacer(),
                PrimaryButton(label: 'Answer', onPressed: () => _save(store), expand: false, height: 44),
              ],
            ),
          ] else ...[
            Tap(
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
                child: Text(
                  store.paired ? 'Waiting for $name' : 'Ask $name tonight',
                  style: context.tt.bodySmall,
                ),
              ),
          ],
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
      nav.go(Nav.moments, section: 2);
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

class _Hints extends StatelessWidget {
  const _Hints();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final games = context.feature('games');
    final distance = context.feature('distance');
    final hints = [
      for (final hint in hintsFor(store))
        if ((hint.go != HintGo.play || games) && (hint.go != HintGo.distance || distance)) hint,
    ];
    if (hints.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('For you'),
        for (final hint in hints)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Tile(
              title: hint.text,
              leading: IconBubble(hint.icon, size: 42),
              trailing: Icon(Icons.chevron_right_rounded, color: context.d.faint),
              onTap: () => followHint(context, hint),
            ),
          ),
      ],
    );
  }
}

class _Pinned extends StatelessWidget {
  const _Pinned();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final note = store.pinnedNote;
    if (note == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Pinned note'),
        Glass(
          gradient: d.wash,
          onTap: () => open(context, const NotesScreen()),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.format_quote_rounded, color: d.primary, size: 26),
              const SizedBox(height: 4),
              Text(note.text, style: Fonts.display(size: 25, color: d.ink, height: 1.22)),
              const SizedBox(height: 12),
              Row(
                children: [
                  PersonAvatar(me: store.isMine(note), size: 24),
                  const SizedBox(width: 8),
                  Text('${store.nameOf(note.author)} · ${ago(note.createdAt)}', style: context.tt.bodySmall),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Drawing extends StatelessWidget {
  const _Drawing();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final doodle = store.latestDoodle;
    if (!context.feature('doodles') ||
        doodle == null ||
        store.isMine(doodle) ||
        DateTime.now().difference(doodle.createdAt).inDays > 3) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('${store.partnerFirst} drew this'),
        Glass(
          padding: const EdgeInsets.all(10),
          onTap: () => open(context, const DoodleScreen()),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: ClipRRect(borderRadius: BorderRadius.circular(16), child: DoodleView(item: doodle)),
          ),
        ),
      ],
    );
  }
}

class _Apart extends StatelessWidget {
  const _Apart();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Far apart'),
        Glass(
          onTap: () => open(context, const DistanceScreen()),
          child: Row(
            children: [
              Expanded(child: side(me.s('city'), clock(DateTime.now()), CrossAxisAlignment.start)),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Floaty(distance: 3, seconds: 3, child: Icon(Icons.flight_rounded, color: d.primary, size: 22)),
                  const SizedBox(height: 4),
                  Text('${CountUp.format(km.round())} km', style: context.tt.labelSmall?.copyWith(color: d.muted)),
                ],
              ),
              Expanded(
                child: side(
                  them.s('city'),
                  theirTime == null ? '--:--' : clock(theirTime),
                  CrossAxisAlignment.end,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final nav = context.read<Nav>();
    final bucket = store.all(Kind.bucket);
    final items = [
      (Icons.mail_rounded, 'Love notes', '${store.count(Kind.note)}', () => open(context, const NotesScreen())),
      if (context.feature('map'))
        (Icons.map_rounded, 'Our places', '${store.count(Kind.place)}', () => nav.go(Nav.moments, section: 1)),
      (
        Icons.flag_rounded,
        'Bucket list',
        '${bucket.where((b) => b.done).length}/${bucket.length}',
        () => nav.go(Nav.moments, section: 2),
      ),
      if (context.feature('distance'))
        (Icons.public_rounded, 'Far apart', '', () => open(context, const DistanceScreen())),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('More'),
        LayoutBuilder(
          builder: (context, box) {
            final width = (box.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (icon, label, count, onTap) in items)
                  SizedBox(
                    width: width,
                    child: Glass(
                      radius: 20,
                      padding: const EdgeInsets.all(14),
                      onTap: onTap,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              IconBubble(icon, size: 40),
                              const Spacer(),
                              if (count.isNotEmpty) Text(count, style: context.tt.labelMedium?.copyWith(color: context.d.muted)),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Soon extends StatelessWidget {
  const _Soon();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final list = store.reminders().take(3).toList();
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Reminders', action: 'See all', onAction: () => context.read<Nav>().go(Nav.days, section: 1)),
        for (final r in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Tile(
              title: r.title,
              subtitle: r.date == null ? null : dateTimeLabel(r.date!),
              leading: Tap(
                radius: 99,
                onTap: () {
                  store.completeReminder(r);
                  Haptic.success();
                },
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: d.primary, width: 2)),
                ),
              ),
              trailing: r.isPrivate ? Icon(Icons.lock_rounded, size: 16, color: d.faint) : null,
              onTap: () => context.read<Nav>().go(Nav.days, section: 1),
            ),
          ),
      ],
    );
  }
}
