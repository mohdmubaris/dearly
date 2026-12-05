import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/models.dart';
import '../../data/store.dart';
import '../../services/media.dart';
import '../../ui/glass.dart';
import '../../ui/motion.dart';
import '../../ui/parts.dart';
import '../../ui/theme.dart';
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

  static List<int> _neighbours(int i) => [
    if (i % _n > 0) i - 1,
    if (i % _n < _n - 1) i + 1,
    if (i >= _n) i - _n,
    if (i < _n * (_n - 1)) i + _n,
  ];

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
      store.add(Kind.game, {
        'game': 'slide',
        'status': 'done',
        'moves': _moves,
        'p1': store.me,
        'p2': store.partnerId,
        'turn': '',
        'winner': store.me,
      });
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
    final d = context.d;
    final photos = _photos(store);
    Uint8List? bytes;
    final photo = _photo;
    if (photo != null) {
      bytes = media.cached(photo);
      if (bytes == null) media.load(photo);
    }
    final best = _best(store);

    Widget choice({required Widget child, required bool selected, required VoidCallback onTap}) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Tap(
        onTap: onTap,
        radius: 16,
        child: AnimatedContainer(
          duration: Motion.fast,
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: d.field,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? d.primary : d.line, width: selected ? 2.5 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
      ),
    );

    return GamePage(
      title: 'Slide puzzle',
      onNew: () => setState(_shuffle),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Tag('$_moves ${_moves == 1 ? 'move' : 'moves'}', icon: Icons.swipe_rounded),
              if (best != null) ...[const SizedBox(width: 8), Tag('Best $best', icon: Icons.emoji_events_rounded, color: d.warn)],
            ],
          ),
          const SizedBox(height: 18),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Glass(
              radius: 28,
              padding: const EdgeInsets.all(8),
              gradient: d.wash,
              child: AspectRatio(
                aspectRatio: 1,
                child: LayoutBuilder(
                  builder: (context, box) {
                    const gap = 6.0;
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
                              child: Tap(
                                onTap: () => _tap(_tiles.indexOf(id)),
                                radius: 16,
                                scale: 0.96,
                                haptic: false,
                                child: _Piece(id: id, n: _n, board: board, bytes: bytes),
                              ),
                            ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 58,
            child: ListView(
              scrollDirection: Axis.horizontal,
              shrinkWrap: true,
              children: [
                choice(
                  selected: _photo == null,
                  onTap: () => setState(() {
                    _photo = null;
                    _shuffle();
                  }),
                  child: Icon(Icons.pin_rounded, color: d.muted),
                ),
                choice(selected: false, onTap: _add, child: Icon(Icons.add_photo_alternate_rounded, color: d.primary)),
                for (final p in photos)
                  choice(
                    selected: _photo == p,
                    onTap: () => setState(() {
                      _photo = p;
                      _shuffle();
                    }),
                    child: Photo(p),
                  ),
              ],
            ),
          ),
          if (_solved) ...[
            const SizedBox(height: 22),
            Text('Solved in $_moves moves', style: context.tt.titleLarge),
            const SizedBox(height: 14),
            PrimaryButton(
              label: 'Play again',
              icon: Icons.refresh_rounded,
              onPressed: () => setState(_shuffle),
              expand: false,
            ),
          ],
        ],
      ),
    );
  }
}

class _Piece extends StatelessWidget {
  const _Piece({required this.id, required this.n, required this.board, required this.bytes});

  final int id;
  final int n;
  final double board;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final image = bytes;
    if (image == null) {
      return Container(
        decoration: BoxDecoration(
          gradient: id == n * n - 1 ? d.gradient : null,
          color: id == n * n - 1 ? null : d.glassStrong,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: d.stroke),
        ),
        alignment: Alignment.center,
        child: id == n * n - 1
            ? const Icon(Icons.favorite_rounded, color: Colors.white, size: 36)
            : Text('${id + 1}', style: Fonts.display(size: 46, color: d.primary)),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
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
