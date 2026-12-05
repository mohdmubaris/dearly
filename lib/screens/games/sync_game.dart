import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/content.dart';
import '../../core/models.dart';
import '../../data/store.dart';
import '../../ui/glass.dart';
import '../../ui/motion.dart';
import '../../ui/parts.dart';
import '../../ui/theme.dart';
import 'common.dart';

class SyncScreen extends StatefulWidget {
  const SyncScreen({super.key});

  static const rounds = 8;

  static void start(Store store) {
    final pairs = [...Live.pairs]..shuffle();
    final chosen = pairs.take(rounds).toList();
    store.add(Kind.game, {
      'game': 'sync',
      'status': 'playing',
      'qa': [for (final p in chosen) p.a],
      'qb': [for (final p in chosen) p.b],
      'p1': store.me,
      'p2': store.partnerId,
      'turn': store.me,
      'winner': '',
    });
  }

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  List<int> _picks = [];
  bool _handed = false;
  String? _gameId;

  void _pick(Store store, Item game, String key, int choice) {
    Haptic.light();
    final total = game.strings('qa').length;
    final next = [..._picks, choice];
    if (next.length < total) {
      setState(() => _picks = next);
      return;
    }
    final otherKey = key == 'a1' ? 'a2' : 'a1';
    final other = game.ints(otherKey);
    final done = other.length == total;
    store.update(game, {
      key: next,
      'turn': key == 'a1' ? game.s('p2') : game.s('p1'),
      if (done) 'status': 'done',
      if (done) 'winner': 'draw',
    });
    setState(() {
      _picks = [];
      _handed = false;
    });
    if (done) {
      var same = 0;
      for (var i = 0; i < total; i++) {
        if (next[i] == other[i]) same++;
      }
      if (same * 4 >= total * 3) Celebrate.hearts(context, count: 22);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final game = store.activeGame('sync');
    if (game == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => SyncScreen.start(store));
      return const GamePage(title: 'In sync', child: SizedBox.shrink());
    }
    if (_gameId != game.id) {
      _gameId = game.id;
      _picks = [];
      _handed = false;
    }
    final qa = game.strings('qa');
    final qb = game.strings('qb');
    final total = qa.length;
    final iAmFirst = game.s('p1') == store.me;
    final myKey = iAmFirst ? 'a1' : 'a2';
    final theirKey = iAmFirst ? 'a2' : 'a1';
    final mine = game.ints(myKey);
    final theirs = game.ints(theirKey);
    final name = store.partnerFirst;

    Widget body;
    if (mine.length == total && theirs.length == total) {
      var same = 0;
      for (var i = 0; i < total; i++) {
        if (mine[i] == theirs[i]) same++;
      }
      final percent = total == 0 ? 0 : (same / total * 100).round();
      body = Column(
        children: [
          Ring(
            progress: total == 0 ? 0 : same / total,
            size: 150,
            stroke: 13,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$percent%', style: Fonts.display(size: 46, color: d.ink)),
                Text('in sync', style: context.tt.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            percent >= 75
                ? 'Two hearts, one mind'
                : percent >= 50
                ? 'Pretty close'
                : 'Opposites attract',
            style: context.tt.titleLarge,
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < total; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Glass(
                radius: 18,
                shadow: false,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                borderColor: mine[i] == theirs[i] ? d.primary.withValues(alpha: 0.5) : null,
                child: Row(
                  children: [
                    Expanded(child: _Answer(text: qa[i], me: mine[i] == 0, them: theirs[i] == 0)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(
                        mine[i] == theirs[i] ? Icons.favorite_rounded : Icons.compare_arrows_rounded,
                        size: 16,
                        color: mine[i] == theirs[i] ? d.primary : d.faint,
                      ),
                    ),
                    Expanded(child: _Answer(text: qb[i], me: mine[i] == 1, them: theirs[i] == 1, end: true)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'New round',
            icon: Icons.refresh_rounded,
            onPressed: () => SyncScreen.start(store),
            expand: false,
          ),
        ],
      );
    } else if (mine.length != total) {
      body = _Questions(
        who: 'Your pick',
        me: true,
        index: _picks.length,
        a: qa,
        b: qb,
        onPick: (c) => _pick(store, game, myKey, c),
      );
    } else if (store.paired) {
      body = Column(
        children: [
          const SizedBox(height: 30),
          const Floaty(child: IconBubble(Icons.hourglass_top_rounded, size: 84)),
          const SizedBox(height: 20),
          Text('Your answers are in', style: context.tt.titleLarge),
          const SizedBox(height: 6),
          Text('Waiting for $name to answer', style: context.tt.bodyMedium?.copyWith(color: d.muted)),
        ],
      );
    } else if (!_handed) {
      body = Column(
        children: [
          const SizedBox(height: 30),
          const Floaty(child: IconBubble(Icons.screen_rotation_alt_rounded, size: 84)),
          const SizedBox(height: 20),
          Text('Pass the phone to $name', style: context.tt.titleLarge),
          const SizedBox(height: 6),
          Text('No peeking at each other\'s answers', style: context.tt.bodyMedium?.copyWith(color: d.muted)),
          const SizedBox(height: 22),
          PrimaryButton(label: 'I am $name', onPressed: () => setState(() => _handed = true), expand: false),
        ],
      );
    } else {
      body = _Questions(
        who: '$name\'s pick',
        me: false,
        index: _picks.length,
        a: qa,
        b: qb,
        onPick: (c) => _pick(store, game, theirKey, c),
      );
    }

    return GamePage(title: 'In sync', onNew: () => SyncScreen.start(store), child: body);
  }
}

class _Answer extends StatelessWidget {
  const _Answer({required this.text, required this.me, required this.them, this.end = false});

  final String text;
  final bool me;
  final bool them;
  final bool end;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        text,
        textAlign: end ? TextAlign.end : TextAlign.start,
        style: context.tt.labelLarge?.copyWith(fontSize: 14, color: me || them ? null : context.d.faint),
      ),
      const SizedBox(height: 4),
      SizedBox(
        height: 20,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (me) const PersonAvatar(me: true, size: 20),
            if (me && them) const SizedBox(width: 4),
            if (them) const PersonAvatar(me: false, size: 20),
          ],
        ),
      ),
    ],
  );
}

class _Questions extends StatelessWidget {
  const _Questions({
    required this.who,
    required this.me,
    required this.index,
    required this.a,
    required this.b,
    required this.onPick,
  });

  final String who;
  final bool me;
  final int index;
  final List<String> a;
  final List<String> b;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final i = index.clamp(0, a.length - 1);
    Widget option(String text, int choice) => Glass(
      radius: 28,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
      onTap: () => onPick(choice),
      child: Center(
        child: Text(text, textAlign: TextAlign.center, style: Fonts.display(size: 34, color: d.ink, height: 1.1)),
      ),
    );
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PersonAvatar(me: me, size: 30),
            const SizedBox(width: 10),
            Text(who, style: context.tt.titleMedium),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            for (var k = 0; k < a.length; k++)
              Expanded(
                child: AnimatedContainer(
                  duration: Motion.medium,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  height: 5,
                  decoration: BoxDecoration(
                    color: k <= i ? d.primary : d.line,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        AnimatedSwitcher(
          duration: Motion.medium,
          switchInCurve: Motion.curve,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(begin: const Offset(0.08, 0), end: Offset.zero).animate(animation),
              child: child,
            ),
          ),
          child: Column(
            key: ValueKey(i),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              option(a[i], 0),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('or', textAlign: TextAlign.center, style: context.tt.titleSmall?.copyWith(color: d.faint)),
              ),
              option(b[i], 1),
            ],
          ),
        ),
      ],
    );
  }
}
