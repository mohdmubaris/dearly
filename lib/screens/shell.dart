import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../ui/glass.dart';
import '../ui/logo.dart';
import '../ui/motion.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';
import 'days.dart';
import 'home.dart';
import 'moments.dart';
import 'partner.dart';
import 'play.dart';
import 'settings.dart';

class _Dest {
  const _Dest(this.id, this.icon, this.active, this.label);

  final int id;
  final IconData icon;
  final IconData active;
  final String label;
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
    final waiting = games ? store.waitingGames() : 0;

    if (context.wide) {
      return Scaffold(
        body: AppBackground(
          child: Row(
            children: [
              _Rail(dests: dests, tab: tab, waiting: waiting, onSelect: (id) => nav.go(id)),
              Expanded(child: body),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: AppBackground(
        child: Stack(
          children: [
            Positioned.fill(child: body),
            Positioned(
              left: 14,
              right: 14,
              bottom: 12 + MediaQuery.paddingOf(context).bottom,
              child: _BottomBar(dests: dests, tab: tab, waiting: waiting, onSelect: (id) => nav.go(id)),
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
    final d = context.d;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Glass(
          blur: true,
          strong: true,
          radius: 30,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              for (var i = 0; i < dests.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: dests[i].id == tab,
                    label: dests[i].label,
                    child: Tap(
                      onTap: () => onSelect(dests[i].id),
                      radius: 24,
                      scale: 0.92,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                AnimatedContainer(
                                  duration: Motion.medium,
                                  curve: Motion.curve,
                                  width: 52,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    gradient: dests[i].id == tab ? d.gradient : null,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Icon(
                                    dests[i].id == tab ? dests[i].active : dests[i].icon,
                                    size: 21,
                                    color: dests[i].id == tab ? Colors.white : d.muted,
                                  ),
                                ),
                                if (dests[i].id == Nav.play && waiting > 0)
                                  Positioned(
                                    right: 6,
                                    top: -1,
                                    child: Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        color: d.warn,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: d.bg2, width: 2),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              dests[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: dests[i].id == tab ? FontWeight.w800 : FontWeight.w600,
                                color: dests[i].id == tab ? d.primary : d.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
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
    final d = context.d;
    final store = context.watch<Store>();
    final days = store.daysTogether;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 4, 16),
        child: SizedBox(
          width: 236,
          child: Glass(
            radius: 30,
            padding: const EdgeInsets.fromLTRB(12, 18, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(padding: EdgeInsets.only(left: 8, bottom: 22), child: Brand(size: 32)),
                for (var i = 0; i < dests.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Tap(
                      onTap: () => onSelect(dests[i].id),
                      radius: 16,
                      child: AnimatedContainer(
                        duration: Motion.medium,
                        curve: Motion.curve,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                        decoration: BoxDecoration(
                          gradient: dests[i].id == tab ? d.gradient : null,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              dests[i].id == tab ? dests[i].active : dests[i].icon,
                              size: 21,
                              color: dests[i].id == tab ? Colors.white : d.muted,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                dests[i].label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.tt.labelLarge?.copyWith(
                                  fontSize: 14.5,
                                  color: dests[i].id == tab ? Colors.white : d.ink,
                                ),
                              ),
                            ),
                            if (dests[i].id == Nav.play && waiting > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(color: d.warn, borderRadius: BorderRadius.circular(99)),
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
                const Spacer(),
                Glass(
                  radius: 20,
                  shadow: false,
                  padding: const EdgeInsets.all(12),
                  gradient: d.wash,
                  onTap: () => open(context, const SettingsScreen()),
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
                              days == null ? 'Settings' : '${CountUp.format(days)} days',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.tt.titleSmall,
                            ),
                            Text('Settings', style: context.tt.bodySmall),
                          ],
                        ),
                      ),
                      Icon(Icons.settings_rounded, size: 18, color: d.muted),
                    ],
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
