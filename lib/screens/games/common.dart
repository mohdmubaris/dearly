import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../data/store.dart';
import '../../ui/anim.dart';
import '../../ui/kit.dart';
import '../../ui/style.dart';

String otherPlayer(Item game, String uid) => uid == game.s('p1') ? game.s('p2') : game.s('p1');

bool gameOver(Item? game) => game == null || game.s('status') != 'playing';

String turnLabel(Store store, Item game) {
  final name = store.partnerFirst;
  if (game.s('status') != 'playing') {
    final winner = game.s('winner');
    if (winner == 'draw' || winner.isEmpty) return 'It is a draw';
    return winner == store.me ? 'You won' : '$name won';
  }
  final turn = game.s('turn');
  if (turn == store.me) return 'Your turn';
  return store.paired ? 'Waiting for $name to play' : '$name\'s turn. Pass the phone';
}

class TurnBar extends StatelessWidget {
  const TurnBar({super.key, required this.store, required this.game});

  final Store store;
  final Item game;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final playing = game.s('status') == 'playing';
    final draw = !playing && (game.s('winner') == 'draw' || game.s('winner').isEmpty);
    final mine = playing ? game.s('turn') == store.me : game.s('winner') == store.me;
    final waiting = playing && !mine && store.paired;
    final won = !playing && !draw;
    return AnimatedSwitcher(
      duration: Motion.medium,
      child: Container(
        key: ValueKey('${game.s('turn')}${game.s('status')}'),
        padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
        decoration: BoxDecoration(
          color: won ? c.accent : c.surface,
          borderRadius: BorderRadius.circular(99),
          border: won ? null : Border.all(color: c.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (draw) const IconSquare(Icons.handshake_outlined, size: 30) else PersonAvatar(me: mine, size: 30),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                turnLabel(store, game),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.tt.titleSmall?.copyWith(color: won ? c.onAccent : null),
              ),
            ),
            if (waiting) ...[const SizedBox(width: 10), const Loader(size: 5)],
          ],
        ),
      ),
    );
  }
}

class GamePage extends StatelessWidget {
  const GamePage({super.key, required this.title, required this.child, this.onNew, this.maxWidth = 560, this.intro});

  final String title;
  final String? intro;
  final Widget child;
  final VoidCallback? onNew;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => AppPage(
    title: title,
    maxWidth: maxWidth,
    actions: [if (onNew != null) RoundButton(icon: Icons.refresh_rounded, tooltip: 'Start a new game', onTap: onNew)],
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(pagePad, 4, pagePad, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (intro != null && intro!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                intro!,
                textAlign: TextAlign.center,
                style: context.tt.bodyMedium?.copyWith(color: context.c.muted),
              ),
            ),
          child,
        ],
      ),
    ),
  );
}

class ScoreRow extends StatelessWidget {
  const ScoreRow({super.key, required this.store, required this.mine, required this.theirs});

  final Store store;
  final int mine;
  final int theirs;

  @override
  Widget build(BuildContext context) {
    Widget side(bool me, int score) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PersonAvatar(me: me, size: 30),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(me ? 'You' : store.partnerFirst, style: context.tt.labelSmall?.copyWith(color: context.c.muted)),
            Text('$score', style: context.tt.titleLarge?.copyWith(height: 1.1)),
          ],
        ),
      ],
    );
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      radius: 16,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          side(true, mine),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text('vs', style: context.tt.labelMedium?.copyWith(color: context.c.faint)),
          ),
          side(false, theirs),
        ],
      ),
    );
  }
}
