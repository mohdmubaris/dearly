import 'package:material_ui/material_ui.dart';

import '../../core/models.dart';
import '../../data/store.dart';
import '../../ui/glass.dart';
import '../../ui/motion.dart';
import '../../ui/parts.dart';
import '../../ui/theme.dart';

String otherPlayer(Item game, String uid) => uid == game.s('p1') ? game.s('p2') : game.s('p1');

bool gameOver(Item? game) => game == null || game.s('status') != 'playing';

String turnLabel(Store store, Item game) {
  final name = store.partnerFirst;
  if (game.s('status') != 'playing') {
    final winner = game.s('winner');
    if (winner == 'draw' || winner.isEmpty) return 'A draw. Well matched.';
    return winner == store.me ? 'You won' : '$name won';
  }
  final turn = game.s('turn');
  if (turn == store.me) return 'Your turn';
  return store.paired ? 'Waiting for $name' : '$name\'s turn';
}

class TurnBar extends StatelessWidget {
  const TurnBar({super.key, required this.store, required this.game});

  final Store store;
  final Item game;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final playing = game.s('status') == 'playing';
    final mine = playing ? game.s('turn') == store.me : game.s('winner') == store.me;
    final waiting = playing && !mine && store.paired;
    return AnimatedSwitcher(
      duration: Motion.medium,
      child: Glass(
        key: ValueKey('${game.s('turn')}${game.s('status')}'),
        radius: 99,
        padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
        gradient: !playing && game.s('winner') != 'draw' ? d.gradient : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (playing || game.s('winner') != 'draw')
              PersonAvatar(me: mine, size: 32)
            else
              const IconBubble(Icons.handshake_rounded, size: 32),
            const SizedBox(width: 10),
            Text(
              turnLabel(store, game),
              style: context.tt.titleSmall?.copyWith(
                fontSize: 15,
                color: !playing && game.s('winner') != 'draw' ? Colors.white : null,
              ),
            ),
            if (waiting) ...[const SizedBox(width: 10), Dots(color: d.primary, size: 5)],
          ],
        ),
      ),
    );
  }
}

class GamePage extends StatelessWidget {
  const GamePage({super.key, required this.title, required this.child, this.onNew, this.maxWidth = 560});

  final String title;
  final Widget child;
  final VoidCallback? onNew;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Screen(
    title: title,
    maxWidth: maxWidth,
    actions: [if (onNew != null) IconBtn(icon: Icons.refresh_rounded, tooltip: 'New game', onTap: onNew)],
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 40),
      child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [child]),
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
        Text('$score', style: context.tt.titleLarge),
      ],
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        side(true, mine),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Text('–', style: context.tt.titleLarge?.copyWith(color: context.d.faint)),
        ),
        side(false, theirs),
      ],
    );
  }
}
