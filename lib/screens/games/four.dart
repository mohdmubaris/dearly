import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../data/store.dart';
import '../../ui/glass.dart';
import '../../ui/motion.dart';
import '../../ui/theme.dart';
import 'common.dart';

class FourScreen extends StatelessWidget {
  const FourScreen({super.key});

  static const cols = 7;
  static const rows = 6;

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
    final d = context.d;
    final game = store.activeGame('four');
    if (game == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => start(store));
      return const GamePage(title: 'Four in a row', child: SizedBox.shrink());
    }
    final board = game.ints('board');
    final line = game.ints('line');
    final last = game.data['last'];
    return GamePage(
      title: 'Four in a row',
      onNew: () => start(store),
      child: Column(
        children: [
          TurnBar(store: store, game: game),
          const SizedBox(height: 24),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Glass(
              radius: 28,
              gradient: d.wash,
              padding: const EdgeInsets.all(10),
              child: AspectRatio(
                aspectRatio: cols / rows,
                child: Row(
                  children: [
                    for (var c = 0; c < cols; c++)
                      Expanded(
                        child: Tap(
                          radius: 16,
                          scale: 1,
                          onTap: () => _drop(context, store, game, c),
                          child: Column(
                            children: [
                              for (var r = 0; r < rows; r++)
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.all(3.5),
                                    child: _Disc(
                                      mark: board.length == cols * rows ? board[r * cols + c] : 0,
                                      win: line.contains(r * cols + c),
                                      fresh: last == r * cols + c,
                                      row: r,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(width: 16, height: 16, decoration: BoxDecoration(gradient: d.gradient, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text(store.nameOf(game.s('p1')), style: context.tt.labelMedium),
              const SizedBox(width: 22),
              Container(width: 16, height: 16, decoration: BoxDecoration(color: d.ink, shape: BoxShape.circle)),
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

class _Disc extends StatelessWidget {
  const _Disc({required this.mark, required this.win, required this.fresh, required this.row});

  final int mark;
  final bool win;
  final bool fresh;
  final int row;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final hole = Container(
      decoration: BoxDecoration(color: d.field, shape: BoxShape.circle, border: Border.all(color: d.line)),
    );
    if (mark == 0) return hole;
    final disc = Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: mark == 1 ? d.gradient : null,
        color: mark == 1 ? null : d.ink,
        border: win ? Border.all(color: Colors.white, width: 3) : null,
        boxShadow: win ? [BoxShadow(color: d.primary.withValues(alpha: 0.6), blurRadius: 14)] : null,
      ),
      child: win ? Icon(Icons.favorite_rounded, size: 16, color: mark == 1 ? Colors.white : d.bg) : null,
    );
    if (!fresh || Motion.off(context)) return disc;
    return TweenAnimationBuilder<double>(
      key: ValueKey('$mark-$row'),
      tween: Tween(begin: -(row + 1).toDouble(), end: 0),
      duration: Duration(milliseconds: 260 + row * 60),
      curve: Curves.bounceOut,
      builder: (context, v, child) => FractionalTranslation(translation: Offset(0, v), child: child),
      child: disc,
    );
  }
}
