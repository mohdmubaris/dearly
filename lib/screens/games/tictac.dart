import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../data/store.dart';
import '../../ui/glass.dart';
import '../../ui/motion.dart';
import '../../ui/theme.dart';
import 'common.dart';

class TicTacScreen extends StatelessWidget {
  const TicTacScreen({super.key});

  static const _lines = [
    [0, 1, 2],
    [3, 4, 5],
    [6, 7, 8],
    [0, 3, 6],
    [1, 4, 7],
    [2, 5, 8],
    [0, 4, 8],
    [2, 4, 6],
  ];

  static void start(Store store) {
    final last = store.activeGame('tictac');
    final first = last != null && last.s('p1') == store.me ? store.partnerId : store.me;
    store.add(Kind.game, {
      'game': 'tictac',
      'status': 'playing',
      'board': List.filled(9, 0),
      'p1': first,
      'p2': first == store.me ? store.partnerId : store.me,
      'turn': first,
      'winner': '',
    });
  }

  void _move(BuildContext context, Store store, Item game, int index) {
    final board = game.ints('board');
    final turn = game.s('turn');
    if (game.s('status') != 'playing' || board.length != 9 || board[index] != 0 || !store.canMove(turn)) return;
    board[index] = turn == game.s('p1') ? 1 : 2;
    List<int>? line;
    for (final l in _lines) {
      if (board[l[0]] != 0 && board[l[0]] == board[l[1]] && board[l[1]] == board[l[2]]) line = l;
    }
    final full = !board.contains(0);
    Haptic.light();
    store.update(game, {
      'board': board,
      'turn': otherPlayer(game, turn),
      if (line != null || full) 'status': 'done',
      if (line != null) 'winner': turn,
      'line': ?line,
      if (line == null && full) 'winner': 'draw',
    });
    if (line != null && (turn == store.me || !store.paired)) {
      Haptic.success();
      Celebrate.hearts(context, count: 22);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final game = store.activeGame('tictac');
    if (game == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => start(store));
      return const GamePage(title: 'Tic-tac-hearts', child: SizedBox.shrink());
    }
    final board = game.ints('board');
    final line = game.ints('line');
    return GamePage(
      title: 'Tic-tac-hearts',
      onNew: () => start(store),
      child: Column(
        children: [
          TurnBar(store: store, game: game),
          const SizedBox(height: 26),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: AspectRatio(
              aspectRatio: 1,
              child: GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (var i = 0; i < 9; i++)
                    Glass(
                      radius: 24,
                      padding: EdgeInsets.zero,
                      gradient: line.contains(i) ? d.gradient : null,
                      onTap: () => _move(context, store, game, i),
                      child: Center(
                        child: board.length == 9 && board[i] != 0
                            ? TweenAnimationBuilder<double>(
                                key: ValueKey('$i-${board[i]}'),
                                tween: Tween(begin: 0.3, end: 1),
                                duration: Motion.medium,
                                curve: Motion.spring,
                                builder: (context, v, child) => Transform.scale(scale: v, child: child),
                                child: Icon(
                                  board[i] == 1 ? Icons.favorite_rounded : Icons.circle_outlined,
                                  size: 56,
                                  color: line.contains(i) ? Colors.white : (board[i] == 1 ? d.primary : d.secondary),
                                ),
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 26),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.favorite_rounded, size: 18, color: d.primary),
              const SizedBox(width: 6),
              Text(store.nameOf(game.s('p1')), style: context.tt.labelMedium),
              const SizedBox(width: 22),
              Icon(Icons.circle_outlined, size: 18, color: d.secondary),
              const SizedBox(width: 6),
              Text(store.nameOf(game.s('p2')), style: context.tt.labelMedium),
            ],
          ),
          if (game.s('status') != 'playing') ...[
            const SizedBox(height: 24),
            PrimaryButton(label: 'Play again', icon: Icons.refresh_rounded, onPressed: () => start(store), expand: false),
          ],
        ],
      ),
    );
  }
}
