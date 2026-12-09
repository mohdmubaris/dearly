import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../data/store.dart';
import '../../ui/anim.dart';
import '../../ui/kit.dart';
import '../../ui/style.dart';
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
  static const _title = 'Memory match';
  static const _intro = 'Turn over two cards on your turn. Find a pair to score a point and go again.';
  static const _names = ['Heart', 'Star', 'Flower', 'Cake', 'Music note', 'Plane', 'Paw', 'Sun'];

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
    store.update(game, {'found': all, 'flip': <int>[], key: score, if (done) 'status': 'done', if (done) 'winner': winner});
    Haptic.success();
    if (done) Celebrate.hearts(context, count: 22);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final game = store.activeGame('memory');
    if (game == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => MemoryScreen.start(store));
      return const GamePage(
        title: _title,
        intro: _intro,
        child: Padding(padding: EdgeInsets.only(top: 40), child: Loader()),
      );
    }
    final order = game.ints('order');
    final found = game.ints('found');
    final flip = game.ints('flip');
    if (flip.length == 2 && order[flip[0]] != order[flip[1]] && store.canMove(game.s('turn'))) {
      _resolveLater(store, game);
    }
    final mine = game.s('p1') == store.me ? game.i('s1') : game.i('s2');
    final theirs = game.s('p1') == store.me ? game.i('s2') : game.i('s1');
    final playing = game.s('status') == 'playing';
    const across = 4;
    final down = (order.length + across - 1) ~/ across;

    Widget card(int i) {
      final kind = order[i] % MemoryScreen.icons.length;
      final up = found.contains(i) || flip.contains(i);
      return _Card(
        icon: MemoryScreen.icons[kind],
        label: up ? 'Card ${i + 1}, ${_names[kind]}${found.contains(i) ? ', matched' : ''}' : 'Card ${i + 1}, face down',
        up: up,
        found: found.contains(i),
        onTap: () => _tap(store, game, i),
      );
    }

    return GamePage(
      title: _title,
      intro: _intro,
      onNew: () => MemoryScreen.start(store),
      child: Column(
        children: [
          TurnBar(store: store, game: game),
          const SizedBox(height: 14),
          ScoreRow(store: store, mine: mine, theirs: theirs),
          const SizedBox(height: 18),
          if (down > 0)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: AspectRatio(
                aspectRatio: across / down,
                child: Column(
                  children: [
                    for (var r = 0; r < down; r++) ...[
                      if (r > 0) const SizedBox(height: 10),
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var col = 0; col < across; col++) ...[
                              if (col > 0) const SizedBox(width: 10),
                              Expanded(child: r * across + col < order.length ? card(r * across + col) : const SizedBox.shrink()),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          if (!playing) ...[
            const SizedBox(height: 24),
            PrimaryButton(label: 'Play again', icon: Icons.refresh_rounded, onPressed: () => MemoryScreen.start(store), expand: false),
          ],
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.icon, required this.label, required this.up, required this.found, required this.onTap});

  final IconData icon;
  final String label;
  final bool up;
  final bool found;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final radius = BorderRadius.circular(16);
    final Widget face = up
        ? Container(
            key: const ValueKey('up'),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: radius,
              border: Border.all(color: found ? c.accent : c.line, width: found ? 2 : 1),
            ),
            child: Icon(icon, color: c.accent, size: 32),
          )
        : Container(
            key: const ValueKey('down'),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.soft,
              borderRadius: radius,
              border: Border.all(color: c.accent.withValues(alpha: 0.2)),
            ),
            child: Icon(Icons.favorite_rounded, color: c.accent.withValues(alpha: 0.45), size: 22),
          );
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        radius: 16,
        haptic: false,
        child: AnimatedOpacity(
          duration: Motion.medium,
          opacity: found ? 0.55 : 1,
          child: AnimatedSwitcher(
            duration: Motion.off(context) ? Duration.zero : Motion.medium,
            layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, ?current]),
            child: face,
          ),
        ),
      ),
    );
  }
}
