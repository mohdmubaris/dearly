import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../ui/glass.dart';
import '../ui/motion.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';
import 'games/cards.dart';
import 'games/doodle.dart';
import 'games/four.dart';
import 'games/memory.dart';
import 'games/quiz.dart';
import 'games/slide.dart';
import 'games/spinner.dart';
import 'games/sync_game.dart';
import 'games/tictac.dart';

Widget gameScreen(String id) => switch (id) {
  'tictac' => const TicTacScreen(),
  'four' => const FourScreen(),
  'memory' => const MemoryScreen(),
  'sync' => const SyncScreen(),
  'quiz' => const QuizScreen(),
  'slide' => const SlideScreen(),
  'cards' => const CardsScreen(),
  'spinner' => const SpinnerScreen(),
  _ => const DoodleScreen(),
};

class _Status {
  const _Status(this.text, {this.hot = false});

  final String text;
  final bool hot;
}

_Status? _statusOf(Store store, String id) {
  switch (id) {
    case 'tictac' || 'four' || 'memory' || 'sync':
      final g = store.activeGame(id);
      if (g == null || g.s('status') != 'playing') return null;
      if (!store.paired) return const _Status('In play');
      return g.s('turn') == store.me ? const _Status('Your turn', hot: true) : const _Status('Waiting');
    case 'quiz':
      final g = store.activeGame(id);
      return g == null || g.i('total') == 0 ? null : _Status('${g.i('score')} / ${g.i('total')}');
    case 'slide':
      int? best;
      for (final g in store.all(Kind.game)) {
        if (g.s('game') != 'slide' || g.i('moves') <= 0) continue;
        if (best == null || g.i('moves') < best) best = g.i('moves');
      }
      return best == null ? null : _Status('Best $best');
    case 'doodle':
      final n = store.count(Kind.doodle);
      return n == 0 ? null : _Status('$n');
  }
  return null;
}

class PlayTab extends StatelessWidget {
  const PlayTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final doodles = context.feature('doodles');
    final list = [
      for (final game in games)
        if (game.id != 'doodle' || doodles) game,
    ];
    return TabPage(
      header: TabHeader(
        title: 'Play',
        subtitle: store.paired ? 'With ${store.partnerFirst}' : 'Pass and play',
      ),
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 250,
            mainAxisExtent: 156,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: list.length,
          itemBuilder: (context, i) {
            final game = list[i];
            final status = _statusOf(store, game.id);
            return Entrance(
              index: i,
              child: Glass(
                radius: 26,
                padding: const EdgeInsets.all(16),
                gradient: status != null && status.hot ? d.wash : null,
                borderColor: status != null && status.hot ? d.primary.withValues(alpha: 0.5) : null,
                onTap: () => open(context, gameScreen(game.id)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconBubble(game.icon, size: 46, solid: status != null && status.hot),
                        const Spacer(),
                        if (status != null) Tag(status.text, color: status.hot ? d.primary : d.muted),
                      ],
                    ),
                    const Spacer(),
                    Text(game.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium),
                    const SizedBox(height: 2),
                    Text(game.hint, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
