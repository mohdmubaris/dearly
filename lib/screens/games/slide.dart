import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../data/store.dart';
import '../../services/media.dart';
import '../../ui/anim.dart';
import '../../ui/kit.dart';
import '../../ui/style.dart';
import 'common.dart';

class SlideScreen extends StatefulWidget {
  const SlideScreen({super.key});

  @override
  State<SlideScreen> createState() => _SlideScreenState();
}

class _SlideScreenState extends State<SlideScreen> {
  static const _n = 3;
  static const _blank = _n * _n - 1;

  List<int> _tiles = List.generate(_n * _n, (i) => i);
  int _moves = 0;
  bool _solved = false;
  String? _photo;
  final List<String> _extra = [];

  @override
  void initState() {
    super.initState();
    final photos = _photos(context.read<Store>());
    if (photos.isNotEmpty) _photo = photos.first;
    _shuffle();
  }

  List<String> _photos(Store store) {
    final out = <String>[..._extra];
    for (final m in store.moments(includeLocked: store.vaultOpen)) {
      for (final p in m.photos) {
        if (!out.contains(p)) out.add(p);
        if (out.length >= 14) return out;
      }
    }
    return out;
  }

  static List<int> _neighbours(int i) => [if (i % _n > 0) i - 1, if (i % _n < _n - 1) i + 1, if (i >= _n) i - _n, if (i < _n * (_n - 1)) i + _n];

  void _shuffle() {
    final r = math.Random();
    final tiles = List.generate(_n * _n, (i) => i);
    var blank = _blank;
    var previous = -1;
    for (var k = 0; k < 160; k++) {
      final options = _neighbours(blank).where((x) => x != previous).toList();
      final next = options[r.nextInt(options.length)];
      tiles[blank] = tiles[next];
      tiles[next] = _blank;
      previous = blank;
      blank = next;
    }
    if (_isSolved(tiles)) {
      final next = _neighbours(blank).first;
      tiles[blank] = tiles[next];
      tiles[next] = _blank;
    }
    _tiles = tiles;
    _moves = 0;
    _solved = false;
  }

  static bool _isSolved(List<int> tiles) {
    for (var i = 0; i < tiles.length; i++) {
      if (tiles[i] != i) return false;
    }
    return true;
  }

  void _tap(int position) {
    if (_solved) return;
    final blank = _tiles.indexOf(_blank);
    if (!_neighbours(blank).contains(position)) return;
    Haptic.light();
    setState(() {
      _tiles[blank] = _tiles[position];
      _tiles[position] = _blank;
      _moves++;
      _solved = _isSolved(_tiles);
    });
    if (_solved) {
      final store = context.read<Store>();
      store.add(Kind.game, {'game': 'slide', 'status': 'done', 'moves': _moves, 'p1': store.me, 'p2': store.partnerId, 'turn': '', 'winner': store.me});
      Haptic.success();
      Celebrate.hearts(context, count: 22);
    }
  }

  Future<void> _add() async {
    final ids = await context.read<Media>().pick(single: true, upload: false);
    if (ids.isEmpty || !mounted) return;
    setState(() {
      _extra.insert(0, ids.first);
      _photo = ids.first;
      _shuffle();
    });
  }

  void _use(String? photo) => setState(() {
    _photo = photo;
    _shuffle();
  });

  int? _best(Store store) {
    int? best;
    for (final g in store.all(Kind.game)) {
      if (g.s('game') != 'slide' || g.i('moves') <= 0) continue;
      if (best == null || g.i('moves') < best) best = g.i('moves');
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final media = context.watch<Media>();
    final c = context.c;
    final photos = _photos(store);
    Uint8List? bytes;
    final photo = _photo;
    if (photo != null) {
      bytes = media.cached(photo);
      if (bytes == null) media.load(photo);
    }
    final best = _best(store);
    final blank = _tiles.indexOf(_blank);
    final movable = _neighbours(blank);

    return GamePage(
      title: 'Photo puzzle',
      intro: 'Slide the pieces to rebuild your photo.',
      onNew: () => setState(_shuffle),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Panel(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              radius: 16,
              child: IntrinsicHeight(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Stat(label: 'Moves', value: '$_moves'),
                    VerticalDivider(width: 1, color: c.line),
                    _Stat(label: 'Best', value: best == null ? '-' : '$best'),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Panel(
                color: c.sunken,
                radius: 18,
                padding: const EdgeInsets.all(6),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: LayoutBuilder(
                    builder: (context, box) {
                      const gap = 4.0;
                      final board = box.maxWidth;
                      final tile = (board - gap * (_n - 1)) / _n;
                      return Stack(
                        children: [
                          for (var id = 0; id < _n * _n; id++)
                            if (id != _blank || _solved)
                              AnimatedPositioned(
                                key: ValueKey(id),
                                duration: Motion.off(context) ? Duration.zero : const Duration(milliseconds: 180),
                                curve: Motion.curve,
                                left: (_tiles.indexOf(id) % _n) * (tile + gap),
                                top: (_tiles.indexOf(id) ~/ _n) * (tile + gap),
                                width: tile,
                                height: tile,
                                child: Semantics(
                                  button: !_solved && movable.contains(_tiles.indexOf(id)),
                                  label: id == _blank ? 'Last piece' : 'Piece ${id + 1}',
                                  hint: !_solved && movable.contains(_tiles.indexOf(id)) ? 'Slide into the gap' : null,
                                  onTap: !_solved && movable.contains(_tiles.indexOf(id)) ? () => _tap(_tiles.indexOf(id)) : null,
                                  excludeSemantics: true,
                                  child: Pressable(
                                    onTap: () => _tap(_tiles.indexOf(id)),
                                    radius: 10,
                                    haptic: false,
                                    child: _Piece(id: id, n: _n, board: board, tile: tile, bytes: bytes),
                                  ),
                                ),
                              ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
          if (_solved) ...[
            const SizedBox(height: 16),
            Panel(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  IconSquare(Icons.celebration_rounded, size: 48, color: c.ok),
                  const SizedBox(height: 12),
                  Text('Solved in $_moves ${_moves == 1 ? 'move' : 'moves'}', style: context.tt.titleLarge, textAlign: TextAlign.center),
                  const SizedBox(height: 4),
                  Text(
                    best != null && _moves <= best ? 'That is the best so far.' : 'The best so far is ${best ?? _moves} moves.',
                    style: context.tt.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(label: 'Play again', icon: Icons.refresh_rounded, onPressed: () => setState(_shuffle)),
                ],
              ),
            ),
          ],
          Section(
            title: 'Picture',
            subtitle: 'Pick one of your memories, or add a photo just for this puzzle.',
            action: 'Add a photo',
            onAction: _add,
            child: SizedBox(
              height: 64,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _Choice(
                    label: 'Use numbers instead of a photo',
                    selected: _photo == null,
                    onTap: () => _use(null),
                    child: Center(
                      child: Text('123', style: context.tt.titleSmall?.copyWith(color: c.muted)),
                    ),
                  ),
                  for (final p in photos) _Choice(label: 'Use this photo', selected: _photo == p, onTap: () => _use(p), child: Photo(p)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: context.tt.labelSmall?.copyWith(color: context.c.muted)),
        const SizedBox(height: 2),
        Text(value, style: context.tt.titleLarge?.copyWith(height: 1.1)),
      ],
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.selected, required this.onTap, required this.child});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: Pressable(
          onTap: onTap,
          radius: 14,
          child: AnimatedContainer(
            duration: Motion.fast,
            width: 64,
            height: 64,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.sunken,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? c.accent : c.line, width: selected ? 2.5 : 1),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _Piece extends StatelessWidget {
  const _Piece({required this.id, required this.n, required this.board, required this.tile, required this.bytes});

  final int id;
  final int n;
  final double board;
  final double tile;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final image = bytes;
    final last = id == n * n - 1;
    if (image == null) {
      return Container(
        decoration: BoxDecoration(color: last ? c.accent : c.soft, borderRadius: BorderRadius.circular(10)),
        alignment: Alignment.center,
        child: last
            ? Icon(Icons.favorite_rounded, color: c.onAccent, size: tile * 0.32)
            : Text(
                '${id + 1}',
                style: context.tt.headlineMedium?.copyWith(color: c.accent, fontSize: tile * 0.38, height: 1),
              ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: OverflowBox(
        minWidth: board,
        maxWidth: board,
        minHeight: board,
        maxHeight: board,
        alignment: Alignment(-1 + 2 * (id % n) / (n - 1), -1 + 2 * (id ~/ n) / (n - 1)),
        child: Image.memory(image, fit: BoxFit.cover, width: board, height: board, gaplessPlayback: true),
      ),
    );
  }
}
