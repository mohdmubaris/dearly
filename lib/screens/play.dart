import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../core/usage.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import 'games/cards.dart';
import 'games/doodle.dart';
import 'games/four.dart';
import 'games/memory.dart';
import 'games/quiz.dart';
import 'games/slide.dart';
import 'games/spinner.dart';
import 'games/sync_game.dart';
import 'games/tictac.dart';
import 'music.dart';
import 'watch.dart';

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
      return g == null || g.i('total') == 0 ? null : _Status('Last ${g.i('score')}/${g.i('total')}');
    case 'slide':
      int? best;
      for (final g in store.all(Kind.game)) {
        if (g.s('game') != 'slide' || g.i('moves') <= 0) continue;
        if (best == null || g.i('moves') < best) best = g.i('moves');
      }
      return best == null ? null : _Status('Best $best moves');
    case 'doodle':
      final n = store.count(Kind.doodle);
      return n == 0 ? null : _Status(n == 1 ? '1 drawing' : '$n drawings');
  }
  return null;
}

class PlayTab extends StatelessWidget {
  const PlayTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final doodles = context.feature('doodles');
    final duo = context.feature('duo');
    final name = store.partnerFirst;
    final list = [
      for (final game in games)
        if ((game.id != 'doodle' || doodles) && (duo || !Usage.duoGames.contains(game.id))) game,
    ];
    final status = {for (final game in list) game.id: _statusOf(store, game.id)};
    final hot = [
      for (final game in list)
        if (status[game.id]?.hot ?? false) game,
    ];
    final together = [
      for (final game in list)
        if (!hot.contains(game) && duo && Usage.duoGames.contains(game.id)) game,
    ];
    final rest = [
      for (final game in list)
        if (!hot.contains(game) && !together.contains(game)) game,
    ];

    Widget grid(List<Choice> items) => TileGrid(
      children: [
        for (final game in items)
          ArtTile(
            seed: games.indexOf(game),
            icon: game.icon,
            title: game.label,
            subtitle: game.hint,
            value: status[game.id]?.text,
            hot: status[game.id]?.hot ?? false,
            onTap: () => open(context, gameScreen(game.id)),
          ),
      ],
    );

    final sections = <(String, String?, List<Choice>)>[
      if (hot.isNotEmpty) ('Your turn', '$name made a move and is waiting for you', hot),
      if (together.isNotEmpty)
        (
          'Play together',
          store.paired ? 'Played on both phones. $name sees each move as it happens.' : 'Played on this phone. Take turns and pass it over.',
          together,
        ),
      if (rest.isNotEmpty) (duo ? 'More to try' : 'Pick one', null, rest),
    ];

    return TabScreen(
      title: 'Play',
      subtitle: duo ? 'Play together, or test how well you know each other.' : 'Test how well you know $name and plan dates.',
      top: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _Chip(icon: Icons.sports_esports_outlined, label: list.length == 1 ? '1 game' : '${list.length} games', dark: true),
          if (hot.isNotEmpty) _Chip(icon: Icons.bolt_rounded, label: hot.length == 1 ? '1 waiting for you' : '${hot.length} waiting for you'),
          if (together.isNotEmpty) _Chip(icon: Icons.people_outline_rounded, label: '${together.length} for two'),
        ],
      ),
      children: [
        const MusicCard(),
        const SizedBox(height: 12),
        const WatchCard(),
        for (var i = 0; i < sections.length; i++) Section(title: sections[i].$1, subtitle: sections[i].$2, top: 26, child: grid(sections[i].$3)),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.label, this.dark = false});

  final IconData icon;
  final String label;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fg = dark ? Colors.white : c.ink;
    return Container(
      height: 36,
      padding: const EdgeInsets.fromLTRB(11, 0, 14, 0),
      decoration: BoxDecoration(
        gradient: dark ? c.gradient : null,
        color: dark ? null : c.glass,
        border: dark ? null : Border.all(color: c.edge),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: dark ? fg : c.accent),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tt.labelMedium?.copyWith(color: fg, fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
