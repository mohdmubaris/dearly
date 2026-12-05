import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../data/store.dart';
import '../../ui/glass.dart';
import '../../ui/motion.dart';
import '../../ui/theme.dart';
import 'common.dart';

class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  static const icons = [
    Icons.favorite_rounded,
    Icons.star_rounded,
    Icons.local_florist_rounded,
    Icons.cake_rounded,
    Icons.music_note_rounded,
    Icons.flight_rounded,
    Icons.pets_rounded,
    Icons.wb_sunny_rounded,
  ];

  static void start(Store store) {
    final last = store.activeGame('memory');
    final first = last != null && last.s('p1') == store.me ? store.partnerId : store.me;
    final order = [
      for (var i = 0; i < icons.length; i++) ...[i, i],
    ]..shuffle();
    store.add(Kind.game, {
      'game': 'memory',
      'status': 'playing',
      'order': order,
      'found': <int>[],
      'flip': <int>[],
      'p1': first,
      'p2': first == store.me ? store.partnerId : store.me,
      'turn': first,
      's1': 0,
      's2': 0,
      'winner': '',
    });
  }

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  Timer? _pending;

  @override
  void dispose() {
    _pending?.cancel();
    super.dispose();
  }

  void _resolveLater(Store store, Item game) {
    if (_pending != null) return;
    _pending = Timer(const Duration(milliseconds: 950), () {
      _pending = null;
      final current = store.find(game.id);
      if (current == null || current.ints('flip').length != 2) return;
      store.update(current, {'flip': <int>[], 'turn': otherPlayer(current, current.s('turn'))});
    });
  }

  void _tap(Store store, Item game, int index) {
    final order = game.ints('order');
    final found = game.ints('found');
    final flip = game.ints('flip');
    final turn = game.s('turn');
    if (game.s('status') != 'playing' || !store.canMove(turn)) return;
    if (found.contains(index) || flip.contains(index) || flip.length >= 2) return;
    Haptic.light();
    final next = [...flip, index];
    if (next.length < 2) {
      store.update(game, {'flip': next});
      return;
    }
    if (order[next[0]] != order[next[1]]) {
      store.update(game, {'flip': next});
      _resolveLater(store, game);
      return;
    }
    final all = [...found, ...next];
    final key = turn == game.s('p1') ? 's1' : 's2';
    final score = game.i(key) + 1;
    final done = all.length == order.length;
    var winner = '';
    if (done) {
      final s1 = key == 's1' ? score : game.i('s1');
      final s2 = key == 's2' ? score : game.i('s2');
      winner = s1 == s2 ? 'draw' : (s1 > s2 ? game.s('p1') : game.s('p2'));
    }
    store.update(game, {
      'found': all,
      'flip': <int>[],
      key: score,
      if (done) 'status': 'done',
      if (done) 'winner': winner,
    });
    Haptic.success();
    if (done) Celebrate.hearts(context, count: 22);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final game = store.activeGame('memory');
    if (game == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => MemoryScreen.start(store));
      return const GamePage(title: 'Memory match', child: SizedBox.shrink());
    }
    final order = game.ints('order');
    final found = game.ints('found');
    final flip = game.ints('flip');
    if (flip.length == 2 && order[flip[0]] != order[flip[1]] && store.canMove(game.s('turn'))) {
      _resolveLater(store, game);
    }
    final mine = game.s('p1') == store.me ? game.i('s1') : game.i('s2');
    final theirs = game.s('p1') == store.me ? game.i('s2') : game.i('s1');
    return GamePage(
      title: 'Memory match',
      onNew: () => MemoryScreen.start(store),
      child: Column(
        children: [
          TurnBar(store: store, game: game),
          const SizedBox(height: 18),
          ScoreRow(store: store, mine: mine, theirs: theirs),
          const SizedBox(height: 18),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: AspectRatio(
              aspectRatio: 1,
              child: GridView.count(
                crossAxisCount: 4,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < order.length; i++)
                    _Card(
                      icon: MemoryScreen.icons[order[i] % MemoryScreen.icons.length],
                      up: found.contains(i) || flip.contains(i),
                      found: found.contains(i),
                      onTap: () => _tap(store, game, i),
                    ),
                ],
              ),
            ),
          ),
          if (game.s('status') != 'playing') ...[
            const SizedBox(height: 24),
            PrimaryButton(
              label: 'Play again',
              icon: Icons.refresh_rounded,
              onPressed: () => MemoryScreen.start(store),
              expand: false,
            ),
          ],
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.icon, required this.up, required this.found, required this.onTap});

  final IconData icon;
  final bool up;
  final bool found;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final back = Container(
      decoration: BoxDecoration(gradient: d.gradient, borderRadius: BorderRadius.circular(18)),
      child: Icon(Icons.favorite_rounded, color: Colors.white.withValues(alpha: 0.5), size: 22),
    );
    final front = AnimatedOpacity(
      duration: Motion.medium,
      opacity: found ? 0.55 : 1,
      child: Container(
        decoration: BoxDecoration(
          color: d.glassStrong,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: found ? d.primary : d.stroke, width: found ? 2 : 1),
        ),
        child: Icon(icon, color: d.primary, size: 34),
      ),
    );
    return Tap(
      onTap: onTap,
      radius: 18,
      scale: 0.94,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: up ? 1 : 0),
        duration: Motion.off(context) ? Duration.zero : const Duration(milliseconds: 340),
        curve: Curves.easeInOut,
        builder: (context, v, _) {
          if (v <= 0.001) return back;
          if (v >= 0.999) return front;
          final showFront = v > 0.5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0016)
              ..rotateY(v * math.pi),
            child: showFront
                ? Transform(alignment: Alignment.center, transform: Matrix4.rotationY(math.pi), child: front)
                : back,
          );
        },
      ),
    );
  }
}
