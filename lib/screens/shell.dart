import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../data/music.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../ui/anim.dart';
import '../ui/art.dart';
import '../ui/brand.dart';
import '../ui/chat_fab.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import 'bucket.dart';
import 'care.dart';
import 'days.dart';
import 'dreams.dart';
import 'home.dart';
import 'moments.dart';
import 'music.dart';
import 'notes.dart';
import 'partner.dart';
import 'places.dart';
import 'play.dart';
import 'settings.dart';

class _Dest {
  const _Dest(this.id, this.icon, this.active, this.label);

  final int id;
  final IconData icon;
  final IconData active;
  final String label;
}

Future<void> addSomething(BuildContext context) {
  final store = context.read<Store>();
  final name = store.partnerFirst;
  final notes = context.feature('notes');
  final map = context.feature('map');
  void pick(BuildContext sheet, Future<void> Function() action) {
    Navigator.of(sheet).pop();
    action();
  }

  return showSheet<void>(
    context,
    title: 'Add something',
    subtitle: 'Choose what you want to add',
    builder: (sheet) => RowGroup(
      children: [
        RowItem(
          icon: Icons.photo_camera_outlined,
          title: 'A memory',
          subtitle: 'Photos and a few words about a day',
          onTap: () => pick(sheet, () => editMoment(context)),
        ),
        RowItem(
          icon: Icons.favorite_border_rounded,
          title: 'Something about $name',
          subtitle: 'A favourite, a size or a gift idea',
          onTap: () => pick(sheet, () => editFact(context, aboutPartner: true)),
        ),
        RowItem(
          icon: Icons.cake_outlined,
          title: 'A special day',
          subtitle: 'A birthday, anniversary or date to count down to',
          onTap: () => pick(sheet, () => editDay(context)),
        ),
        RowItem(
          icon: Icons.notifications_none_rounded,
          title: 'A reminder',
          subtitle: 'We remind you at the time you pick',
          onTap: () => pick(sheet, () => editReminder(context)),
        ),
        if (notes)
          RowItem(
            icon: Icons.mail_outline_rounded,
            title: 'A love note',
            subtitle: '$name can read it in the app',
            onTap: () => pick(sheet, () => editNote(context)),
          ),
        if (map)
          RowItem(
            icon: Icons.place_outlined,
            title: 'A place',
            subtitle: 'Somewhere you went or want to go',
            onTap: () => pick(sheet, () => editPlace(context)),
          ),
        RowItem(
          icon: Icons.flag_outlined,
          title: 'A bucket list plan',
          subtitle: 'Something to do together one day',
          onTap: () => pick(sheet, () => editBucket(context)),
        ),
        RowItem(
          icon: Icons.track_changes_rounded,
          title: 'A goal',
          subtitle: 'Steps, a target date and a reminder',
          onTap: () => pick(sheet, () => editGoal(context)),
        ),
        RowItem(
          icon: Icons.dashboard_customize_outlined,
          title: 'Something for the vision board',
          subtitle: 'A photo or a few words you dream about',
          onTap: () => pick(sheet, () => editVision(context)),
        ),
        if (!store.solo)
          RowItem(
            icon: Icons.volunteer_activism_outlined,
            title: 'How I feel',
            subtitle: 'Tell $name what would help, like a treat or a call',
            onTap: () => pick(sheet, () => open<void>(context, const CareScreen())),
          ),
      ],
    ),
  );
}

class Shell extends StatelessWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<Nav>();
    final store = context.watch<Store>();
    final games = context.feature('games');
    final dests = [
      const _Dest(Nav.home, Icons.home_outlined, Icons.home_rounded, 'Home'),
      _Dest(Nav.partner, Icons.favorite_border_rounded, Icons.favorite_rounded, store.partnerFirst),
      const _Dest(Nav.moments, Icons.photo_library_outlined, Icons.photo_library_rounded, 'Moments'),
      if (games) const _Dest(Nav.play, Icons.sports_esports_outlined, Icons.sports_esports_rounded, 'Play'),
      const _Dest(Nav.days, Icons.event_outlined, Icons.event_rounded, 'Days'),
    ];
    final tab = dests.any((x) => x.id == nav.tab) ? nav.tab : Nav.home;
    final page = switch (tab) {
      Nav.partner => const PartnerTab(),
      Nav.moments => const MomentsTab(),
      Nav.play => const PlayTab(),
      Nav.days => const DaysTab(),
      _ => const HomeTab(),
    };
    final body = AnimatedSwitcher(
      duration: Motion.medium,
      switchInCurve: Motion.curve,
      child: KeyedSubtree(key: ValueKey(tab), child: page),
    );
    final waiting = games && context.feature('duo') ? store.waitingGames() : 0;
    void select(int id) => nav.go(id);
    final lifted = tab == Nav.moments || tab == Nav.days;
    final status = store.solo || !store.signedIn ? '' : (store.activeListen?.s('status') ?? '');
    final listening = status == MusicKeys.playing || status == MusicKeys.paused;
    final inset = MediaQuery.paddingOf(context).bottom;

    if (context.wide) {
      return Scaffold(
        backgroundColor: context.c.bg,
        body: Backdrop(
          child: Stack(
            children: [
              Positioned.fill(
                child: Row(
                  children: [
                    _Rail(dests: dests, tab: tab, waiting: waiting, onSelect: select),
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(child: body),
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 620),
                              child: const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 12), child: ListeningBar()),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedPositioned(
                duration: Motion.medium,
                curve: Motion.curve,
                right: 24,
                bottom: 24 + inset + (lifted ? 66 : 0) + (listening ? 68 : 0),
                child: const ChatFab(),
              ),
            ],
          ),
        ),
      );
    }

    final bottom = inset;
    return Scaffold(
      backgroundColor: context.c.bg,
      body: Backdrop(
        child: Stack(
          children: [
            Positioned.fill(child: body),
            Positioned(
              left: 14,
              right: 14,
              bottom: 12 + bottom,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: const Padding(padding: EdgeInsets.only(bottom: 8), child: ListeningBar()),
                    ),
                  ),
                  _BottomBar(dests: dests, tab: tab, waiting: waiting, onSelect: select),
                ],
              ),
            ),
            AnimatedPositioned(
              duration: Motion.medium,
              curve: Motion.curve,
              right: 18,
              bottom: bottom + 96 + (lifted ? 62 : 0) + (listening ? 64 : 0),
              child: const ChatFab(),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.dests, required this.tab, required this.waiting, required this.onSelect});

  final List<_Dest> dests;
  final int tab;
  final int waiting;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Frosted(
          strong: true,
          radius: BorderRadius.circular(30),
          padding: const EdgeInsets.all(6),
          child: LayoutBuilder(
            builder: (context, box) {
              final each = box.maxWidth / dests.length;
              final at = dests.indexWhere((d) => d.id == tab);
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: Motion.off(context) ? Duration.zero : const Duration(milliseconds: 420),
                    curve: Curves.easeOutBack,
                    left: (at < 0 ? 0 : at) * each + (each - 52) / 2,
                    top: 4,
                    width: 52,
                    height: 32,
                    child: AnimatedOpacity(
                      duration: Motion.fast,
                      opacity: at < 0 ? 0 : 1,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: c.gradient,
                          borderRadius: BorderRadius.circular(99),
                          boxShadow: [BoxShadow(color: c.accent.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 5), spreadRadius: -4)],
                        ),
                        child: Grainy(radius: BorderRadius.circular(99), amount: 0.2, child: const SizedBox.expand()),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (final dest in dests)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: dest.id == tab,
                            label: dest.label,
                            excludeSemantics: true,
                            child: Pressable(
                              radius: 24,
                              onTap: () => onSelect(dest.id),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        SizedBox(
                                          width: 52,
                                          height: 32,
                                          child: Center(
                                            child: TweenAnimationBuilder<Color?>(
                                              duration: Motion.medium,
                                              tween: ColorTween(end: dest.id == tab ? Colors.white : c.muted),
                                              builder: (context, color, _) => Icon(dest.id == tab ? dest.active : dest.icon, size: 21, color: color),
                                            ),
                                          ),
                                        ),
                                        if (dest.id == Nav.play && waiting > 0)
                                          Positioned(
                                            right: 6,
                                            top: -1,
                                            child: Container(
                                              width: 10,
                                              height: 10,
                                              decoration: BoxDecoration(
                                                color: c.warn,
                                                shape: BoxShape.circle,
                                                border: Border.all(color: c.surface, width: 2),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    AnimatedDefaultTextStyle(
                                      duration: Motion.fast,
                                      style: TextStyle(
                                        fontFamily: context.tt.labelSmall?.fontFamily,
                                        fontSize: 11,
                                        fontWeight: dest.id == tab ? FontWeight.w800 : FontWeight.w600,
                                        color: dest.id == tab ? c.accent : c.muted,
                                      ),
                                      child: Text(dest.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.dests, required this.tab, required this.waiting, required this.onSelect});

  final List<_Dest> dests;
  final int tab;
  final int waiting;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.watch<Store>();
    final days = store.daysTogether;
    return SafeArea(
      right: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 4, 16),
        child: SizedBox(
          width: 244,
          child: Panel(
            radius: 30,
            padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(padding: EdgeInsets.only(left: 8, bottom: 20), child: Brand(size: 30)),
                PrimaryButton(label: 'Add something', icon: Icons.add_rounded, height: 46, onPressed: () => addSomething(context)),
                const SizedBox(height: 16),
                for (final dest in dests)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Semantics(
                      button: true,
                      selected: dest.id == tab,
                      label: dest.label,
                      excludeSemantics: true,
                      child: Pressable(
                        onTap: () => onSelect(dest.id),
                        radius: 16,
                        child: AnimatedContainer(
                          duration: Motion.medium,
                          curve: Motion.curve,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                          decoration: BoxDecoration(gradient: dest.id == tab ? c.gradient : null, borderRadius: BorderRadius.circular(16)),
                          child: Row(
                            children: [
                              Icon(dest.id == tab ? dest.active : dest.icon, size: 21, color: dest.id == tab ? Colors.white : c.muted),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  dest.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.tt.labelLarge?.copyWith(fontSize: 14.5, color: dest.id == tab ? Colors.white : c.ink),
                                ),
                              ),
                              if (dest.id == Nav.play && waiting > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(color: c.warn, borderRadius: BorderRadius.circular(99)),
                                  child: Text(
                                    '$waiting',
                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                Pressable(
                  radius: 20,
                  onTap: () => open(context, const SettingsScreen()),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(gradient: c.wash, borderRadius: BorderRadius.circular(20)),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 54,
                          height: 36,
                          child: Stack(
                            children: [
                              Positioned(left: 0, child: PersonAvatar(me: true, size: 36)),
                              Positioned(right: 0, child: PersonAvatar(me: false, size: 36)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                days == null ? 'Settings' : '${groupDigits(days)} days',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.tt.titleSmall,
                              ),
                              Text('Settings', style: context.tt.bodySmall),
                            ],
                          ),
                        ),
                        Icon(Icons.settings_rounded, size: 18, color: c.muted),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
