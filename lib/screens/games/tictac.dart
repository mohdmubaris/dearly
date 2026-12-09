import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../data/store.dart';
import '../../ui/anim.dart';
import '../../ui/kit.dart';
import '../../ui/style.dart';
import 'common.dart';

class TicTacScreen extends StatelessWidget {
  const TicTacScreen({super.key});

  static const _title = 'Tic-tac-hearts';
  static const _intro = 'Take turns to mark a square. Get three in a row, in any direction, to win.';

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
    final c = context.c;
    final game = store.activeGame('tictac');
    if (game == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => start(store));
      return const GamePage(
        title: _title,
        intro: _intro,
        child: Padding(padding: EdgeInsets.only(top: 40), child: Loader()),
      );
    }
    final board = game.ints('board');
    final line = game.ints('line');
    final name = store.partnerFirst;
    final playing = game.s('status') == 'playing';
    final canPlay = playing && board.length == 9 && store.canMove(game.s('turn'));
    bool mine(int mark) => (mark == 1 ? game.s('p1') : game.s('p2')) == store.me;

    Widget cell(int i) {
      final mark = board.length == 9 ? board[i] : 0;
      final label = mark == 0
          ? 'Square ${i + 1}, empty'
          : mine(mark)
          ? 'Square ${i + 1}, your heart'
          : 'Square ${i + 1}, $name\'s ring';
      return _Cell(
        key: ValueKey('tictac-cell-$i'),
        mark: mark,
        mine: mark != 0 && mine(mark),
        win: line.contains(i),
        label: label,
        onTap: canPlay && mark == 0 ? () => _move(context, store, game, i) : null,
      );
    }

    Widget legend(IconData icon, Color color, String who) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Text(who, style: context.tt.labelMedium),
      ],
    );

    return GamePage(
      title: _title,
      intro: _intro,
      onNew: () => start(store),
      child: Column(
        children: [
          TurnBar(store: store, game: game),
          const SizedBox(height: 20),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: AspectRatio(
              aspectRatio: 1,
              child: Column(
                children: [
                  for (var r = 0; r < 3; r++) ...[
                    if (r > 0) const SizedBox(height: 10),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var col = 0; col < 3; col++) ...[if (col > 0) const SizedBox(width: 10), Expanded(child: cell(r * 3 + col))],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 22,
            runSpacing: 8,
            children: [legend(Icons.favorite_rounded, c.accent, 'You'), legend(Icons.circle_outlined, c.ink, name)],
          ),
          if (!playing) ...[
            const SizedBox(height: 24),
            PrimaryButton(label: 'Play again', icon: Icons.refresh_rounded, onPressed: () => start(store), expand: false),
          ],
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({super.key, required this.mark, required this.mine, required this.win, required this.label, this.onTap});

  final int mark;
  final bool mine;
  final bool win;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final Widget face = mark == 0
        ? const SizedBox.shrink(key: ValueKey('empty'))
        : Icon(mine ? Icons.favorite_rounded : Icons.circle_outlined, key: ValueKey('mark-$mark'), size: 52, color: mine ? c.accent : c.ink);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        radius: 18,
        haptic: false,
        child: AnimatedContainer(
          duration: Motion.fast,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: win ? c.soft : c.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: win ? c.accent : c.line, width: win ? 2 : 1),
          ),
          child: AnimatedSwitcher(duration: Motion.off(context) ? Duration.zero : Motion.fast, child: face),
        ),
      ),
    );
  }
}
