import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../data/store.dart';
import '../../ui/anim.dart';
import '../../ui/kit.dart';
import '../../ui/style.dart';
import 'common.dart';

class FourScreen extends StatelessWidget {
  const FourScreen({super.key});

  static const cols = 7;
  static const rows = 6;

  static const _title = 'Four in a row';
  static const _intro = 'Tap a column to drop a piece. Line up four, across, down or diagonally, to win.';

  static void start(Store store) {
    final last = store.activeGame('four');
    final first = last != null && last.s('p1') == store.me ? store.partnerId : store.me;
    store.add(Kind.game, {
      'game': 'four',
      'status': 'playing',
      'board': List.filled(cols * rows, 0),
      'p1': first,
      'p2': first == store.me ? store.partnerId : store.me,
      'turn': first,
      'winner': '',
    });
  }

  static List<int>? _winner(List<int> board, int mark) {
    const dirs = [(1, 0), (0, 1), (1, 1), (1, -1)];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        for (final (dc, dr) in dirs) {
          final cells = <int>[];
          for (var k = 0; k < 4; k++) {
            final cc = c + dc * k;
            final rr = r + dr * k;
            if (cc < 0 || cc >= cols || rr < 0 || rr >= rows || board[rr * cols + cc] != mark) break;
            cells.add(rr * cols + cc);
          }
          if (cells.length == 4) return cells;
        }
      }
    }
    return null;
  }

  void _drop(BuildContext context, Store store, Item game, int col) {
    final board = game.ints('board');
    final turn = game.s('turn');
    if (game.s('status') != 'playing' || board.length != cols * rows || !store.canMove(turn)) return;
    var row = rows - 1;
    while (row >= 0 && board[row * cols + col] != 0) {
      row--;
    }
    if (row < 0) return;
    final mark = turn == game.s('p1') ? 1 : 2;
    board[row * cols + col] = mark;
    final line = _winner(board, mark);
    final full = !board.contains(0);
    Haptic.light();
    store.update(game, {
      'board': board,
      'last': row * cols + col,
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
    final game = store.activeGame('four');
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
    final last = game.data['last'];
    final name = store.partnerFirst;
    final ready = board.length == cols * rows;
    final playing = game.s('status') == 'playing';
    final canPlay = playing && ready && store.canMove(game.s('turn'));
    bool mine(int mark) => (mark == 1 ? game.s('p1') : game.s('p2')) == store.me;

    Widget column(int col) {
      final free = canPlay && board[col] == 0;
      return Semantics(
        button: true,
        enabled: free,
        label: 'Drop a piece in column ${col + 1}',
        excludeSemantics: true,
        child: MouseRegion(
          cursor: free ? SystemMouseCursors.click : MouseCursor.defer,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _drop(context, store, game, col),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var r = 0; r < rows; r++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(3.5),
                      child: _Disc(
                        mark: ready ? board[r * cols + col] : 0,
                        mine: ready && board[r * cols + col] != 0 && mine(board[r * cols + col]),
                        win: line.contains(r * cols + col),
                        fresh: last == r * cols + col,
                        row: r,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    Widget legend(Color color, String who) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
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
            constraints: const BoxConstraints(maxWidth: 460),
            child: Panel(
              radius: 22,
              padding: const EdgeInsets.all(8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: cols / rows,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [for (var col = 0; col < cols; col++) Expanded(child: column(col))],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Wrap(alignment: WrapAlignment.center, spacing: 22, runSpacing: 8, children: [legend(c.accent, 'You'), legend(c.ink, name)]),
          if (!playing) ...[
            const SizedBox(height: 24),
            PrimaryButton(label: 'Play again', icon: Icons.refresh_rounded, onPressed: () => start(store), expand: false),
          ],
        ],
      ),
    );
  }
}

class _Disc extends StatelessWidget {
  const _Disc({required this.mark, required this.mine, required this.win, required this.fresh, required this.row});

  final int mark;
  final bool mine;
  final bool win;
  final bool fresh;
  final int row;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (mark == 0) {
      return Container(
        decoration: BoxDecoration(
          color: c.sunken,
          shape: BoxShape.circle,
          border: Border.all(color: c.line),
        ),
      );
    }
    final color = mine ? c.accent : c.ink;
    final Widget disc = win
        ? Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2.5),
            ),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(Icons.favorite_rounded, size: 14, color: mine ? c.onAccent : c.bg),
            ),
          )
        : Container(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          );
    if (!fresh || Motion.off(context)) return disc;
    return TweenAnimationBuilder<double>(
      key: ValueKey('$mark-$row'),
      tween: Tween(begin: -(row + 1).toDouble(), end: 0),
      duration: Duration(milliseconds: 220 + row * 40),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => FractionalTranslation(translation: Offset(0, v), child: child),
      child: disc,
    );
  }
}
