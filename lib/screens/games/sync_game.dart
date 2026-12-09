import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/content.dart';
import '../../core/models.dart';
import '../../data/store.dart';
import '../../ui/anim.dart';
import '../../ui/kit.dart';
import '../../ui/style.dart';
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
  static const _title = 'Same answer?';
  static const _intro = 'You both pick this or that, then see if you matched.';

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
    store.update(game, {key: next, 'turn': key == 'a1' ? game.s('p2') : game.s('p1'), if (done) 'status': 'done', if (done) 'winner': 'draw'});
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
    final game = store.activeGame('sync');
    if (game == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => SyncScreen.start(store));
      return const GamePage(
        title: _title,
        intro: _intro,
        child: Padding(padding: EdgeInsets.only(top: 40), child: Loader()),
      );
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Panel(
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
            child: Column(
              children: [
                Ring(
                  progress: total == 0 ? 0 : same / total,
                  size: 136,
                  stroke: 12,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$percent%', style: context.tt.headlineMedium?.copyWith(height: 1.1)),
                      Text('matched', style: context.tt.bodySmall),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  percent >= 75
                      ? 'You think alike'
                      : percent >= 50
                      ? 'Pretty close'
                      : 'Opposites attract',
                  textAlign: TextAlign.center,
                  style: context.tt.titleLarge,
                ),
                const SizedBox(height: 4),
                Text('You picked the same answer $same of $total times.', textAlign: TextAlign.center, style: context.tt.bodySmall),
              ],
            ),
          ),
          Section(
            title: 'Your answers',
            subtitle: 'The photos show who picked what.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 2, bottom: 10),
                  child: Row(
                    children: [
                      const PersonAvatar(me: true, size: 20),
                      const SizedBox(width: 6),
                      Text('You', style: context.tt.labelMedium),
                      const SizedBox(width: 16),
                      const PersonAvatar(me: false, size: 20),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.labelMedium),
                      ),
                    ],
                  ),
                ),
                RowGroup(
                  indent: 14,
                  children: [for (var i = 0; i < total; i++) _ResultRow(a: qa[i], b: i < qb.length ? qb[i] : '', mine: mine[i], theirs: theirs[i], name: name)],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: 'Play a new round', icon: Icons.refresh_rounded, onPressed: () => SyncScreen.start(store)),
        ],
      );
    } else if (mine.length != total) {
      body = _Questions(
        who: 'Your turn',
        help: store.paired ? '$name cannot see your picks until they have answered too.' : 'Pick on your own. Then hand the phone to $name.',
        me: true,
        index: _picks.length,
        a: qa,
        b: qb,
        onPick: (choice) => _pick(store, game, myKey, choice),
      );
    } else if (store.paired) {
      body = _Message(
        icon: Icons.hourglass_top_rounded,
        title: 'Your answers are in',
        message: 'Waiting for $name to answer. The results show here as soon as they are done.',
        footer: const Loader(),
      );
    } else if (!_handed) {
      body = _Message(
        icon: Icons.screen_rotation_alt_rounded,
        title: 'Pass the phone to $name',
        message: 'Your answers are saved. No peeking at each other\'s answers.',
        footer: PrimaryButton(label: 'Start $name\'s turn', icon: Icons.arrow_forward_rounded, onPressed: () => setState(() => _handed = true)),
      );
    } else {
      body = _Questions(
        who: '$name\'s turn',
        help: 'Pick on your own. Then you both see the results.',
        me: false,
        index: _picks.length,
        a: qa,
        b: qb,
        onPick: (choice) => _pick(store, game, theirKey, choice),
      );
    }

    return GamePage(title: _title, intro: _intro, onNew: () => SyncScreen.start(store), child: body);
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.message, required this.footer});

  final IconData icon;
  final String title;
  final String message;
  final Widget footer;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: IconSquare(icon, size: 56)),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: context.tt.titleLarge),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: context.tt.bodyMedium?.copyWith(color: context.c.muted),
        ),
        const SizedBox(height: 20),
        Center(child: footer),
      ],
    ),
  );
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.a, required this.b, required this.mine, required this.theirs, required this.name});

  final String a;
  final String b;
  final int mine;
  final int theirs;
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final match = mine == theirs;
    final myPick = mine == 0 ? a : b;
    final theirPick = theirs == 0 ? a : b;
    return Semantics(
      label: match ? 'You both picked $myPick' : 'You picked $myPick, $name picked $theirPick',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: _Answer(text: a, me: mine == 0, them: theirs == 0),
            ),
            SizedBox(width: 40, child: Icon(match ? Icons.favorite_rounded : Icons.compare_arrows_rounded, size: 18, color: match ? c.accent : c.faint)),
            Expanded(
              child: _Answer(text: b, me: mine == 1, them: theirs == 1, end: true),
            ),
          ],
        ),
      ),
    );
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
        style: context.tt.titleSmall?.copyWith(color: me || them ? null : context.c.faint),
      ),
      const SizedBox(height: 6),
      SizedBox(
        height: 22,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (me) const PersonAvatar(me: true, size: 22),
            if (me && them) const SizedBox(width: 4),
            if (them) const PersonAvatar(me: false, size: 22),
          ],
        ),
      ),
    ],
  );
}

class _Questions extends StatelessWidget {
  const _Questions({required this.who, required this.help, required this.me, required this.index, required this.a, required this.b, required this.onPick});

  final String who;
  final String help;
  final bool me;
  final int index;
  final List<String> a;
  final List<String> b;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (a.isEmpty) return const SizedBox.shrink();
    final i = index.clamp(0, a.length - 1);
    Widget option(String text, int choice) => Semantics(
      button: true,
      label: 'Pick $text',
      onTap: () => onPick(choice),
      excludeSemantics: true,
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
        onTap: () => onPick(choice),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: context.tt.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  PersonAvatar(me: me, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(who, style: context.tt.titleMedium),
                        Text(help, style: context.tt.bodySmall),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text('Question ${i + 1} of ${a.length}', style: context.tt.labelMedium?.copyWith(color: c.muted)),
              const SizedBox(height: 8),
              ProgressBar(value: (i + 1) / a.length),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Which do you prefer?',
          textAlign: TextAlign.center,
          style: context.tt.titleMedium?.copyWith(color: c.muted),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: Motion.medium,
          switchInCurve: Motion.curve,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(animation),
              child: child,
            ),
          ),
          child: Column(
            key: ValueKey(i),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              option(a[i], 0),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  'or',
                  textAlign: TextAlign.center,
                  style: context.tt.titleSmall?.copyWith(color: c.faint),
                ),
              ),
              option(i < b.length ? b[i] : '', 1),
            ],
          ),
        ),
      ],
    );
  }
}
