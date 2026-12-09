import 'dart:math' as math;

import 'package:flutter/gestures.dart' show EagerGestureRecognizer, kPrimaryButton;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/dates.dart';
import '../../core/models.dart';
import '../../data/store.dart';
import '../../ui/anim.dart';
import '../../ui/kit.dart';
import '../../ui/style.dart';

const doodlePaper = Color(0xFFFFFBF8);
const _reference = 360.0;
const _maxPoints = 5000;

class _Stroke {
  _Stroke(this.color, this.width);

  final int color;
  final double width;
  final List<double> points = [];

  Map<String, dynamic> toJson() => {
    'c': color,
    'w': width,
    'p': [for (final v in points) (v * 10000).round() / 10000],
  };
}

List<_Stroke> _parse(Item item) {
  final raw = item.data['strokes'];
  final out = <_Stroke>[];
  if (raw is! List) return out;
  for (final s in raw) {
    if (s is! Map) continue;
    final c = s['c'];
    final w = s['w'];
    final p = s['p'];
    if (c is! num || p is! List) continue;
    final stroke = _Stroke(c.toInt(), w is num ? w.toDouble() : 5)..points.addAll(p.whereType<num>().map((e) => e.toDouble()));
    if (stroke.points.length >= 2) out.add(stroke);
  }
  return out;
}

void _paintStrokes(Canvas canvas, Size size, List<_Stroke> strokes) {
  final scale = size.width / _reference;
  for (final s in strokes) {
    final pts = [for (var i = 0; i + 1 < s.points.length; i += 2) Offset(s.points[i] * size.width, s.points[i + 1] * size.height)];
    if (pts.isEmpty) continue;
    final paint = Paint()
      ..color = Color(s.color)
      ..strokeWidth = s.width * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    if (pts.length == 1) {
      canvas.drawCircle(pts.first, s.width * scale / 2, paint..style = PaintingStyle.fill);
      continue;
    }
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length - 1; i++) {
      final mid = (pts[i] + pts[i + 1]) / 2;
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    canvas.drawPath(path, paint);
  }
}

class DoodleView extends StatelessWidget {
  const DoodleView({super.key, required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: doodlePaper,
    child: SizedBox.expand(child: CustomPaint(painter: _StaticPainter(_parse(item), item.updatedAt))),
  );
}

class _StaticPainter extends CustomPainter {
  _StaticPainter(this.strokes, this.stamp);

  final List<_Stroke> strokes;
  final DateTime stamp;

  @override
  void paint(Canvas canvas, Size size) => _paintStrokes(canvas, size, strokes);

  @override
  bool shouldRepaint(_StaticPainter old) => old.stamp != stamp || old.strokes.length != strokes.length;
}

class _Sketch extends ChangeNotifier {
  final List<_Stroke> strokes = [];
  int _count = 0;

  bool get isEmpty => strokes.isEmpty;

  void start(_Stroke stroke, double x, double y) {
    if (_count >= _maxPoints) return;
    stroke.points.addAll([x, y]);
    strokes.add(stroke);
    _count++;
    notifyListeners();
  }

  void extend(double x, double y) {
    if (strokes.isEmpty || _count >= _maxPoints) return;
    final p = strokes.last.points;
    final dx = x - p[p.length - 2];
    final dy = y - p[p.length - 1];
    if (math.sqrt(dx * dx + dy * dy) < 0.004) return;
    p.addAll([x, y]);
    _count++;
    notifyListeners();
  }

  void undo() {
    if (strokes.isEmpty) return;
    _count -= strokes.removeLast().points.length ~/ 2;
    notifyListeners();
  }

  void clear() {
    strokes.clear();
    _count = 0;
    notifyListeners();
  }
}

class _LivePainter extends CustomPainter {
  _LivePainter(this.sketch) : super(repaint: sketch);

  final _Sketch sketch;

  @override
  void paint(Canvas canvas, Size size) => _paintStrokes(canvas, size, sketch.strokes);

  @override
  bool shouldRepaint(_LivePainter old) => old.sketch != sketch;
}

class DoodleScreen extends StatefulWidget {
  const DoodleScreen({super.key});

  @override
  State<DoodleScreen> createState() => _DoodleScreenState();
}

class _DoodleScreenState extends State<DoodleScreen> {
  static const _colors = [0xFF1F1A1D, 0xFFE8365D, 0xFFF2622E, 0xFFFFC83D, 0xFF0FA37F, 0xFF2F7BF6, 0xFF8B5CF6];
  static const _colorNames = ['Black', 'Red', 'Orange', 'Yellow', 'Green', 'Blue', 'Purple'];
  static const _widths = [3.0, 6.0, 12.0];
  static const _widthNames = ['Thin', 'Medium', 'Thick'];

  final _sketch = _Sketch();
  int _color = _colors[1];
  double _width = _widths[1];
  int? _pointer;

  @override
  void dispose() {
    _sketch.dispose();
    super.dispose();
  }

  void _send() {
    if (_sketch.isEmpty) return;
    final store = context.read<Store>();
    store.add(Kind.doodle, {
      'strokes': [for (final s in _sketch.strokes) s.toJson()],
    });
    _sketch.clear();
    Haptic.success();
    Celebrate.hearts(context, count: 18);
    toast(context, store.paired ? 'Sent to ${store.partnerFirst}' : 'Saved');
  }

  Future<void> _delete(BuildContext sheet, Item item) async {
    final store = context.read<Store>();
    final ok = await confirm(
      sheet,
      title: 'Delete this drawing?',
      message: store.paired ? 'It is removed for you and ${store.partnerFirst}. This cannot be undone.' : 'This cannot be undone.',
    );
    if (!ok) return;
    store.remove(item);
    if (sheet.mounted) Navigator.of(sheet).pop();
  }

  void _view(Item item) {
    final store = context.read<Store>();
    final mine = store.isMine(item);
    showSheet<void>(
      context,
      title: mine ? 'You drew this' : '${store.partnerFirst} drew this',
      subtitle: ago(item.createdAt),
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: Container(
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: sheet.c.line),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: DoodleView(item: item),
              ),
            ),
          ),
          if (mine) ...[
            const SizedBox(height: 16),
            SecondaryButton(label: 'Delete drawing', icon: Icons.delete_outline_rounded, color: sheet.c.bad, onPressed: () => _delete(sheet, item)),
          ],
        ],
      ),
    );
  }

  Widget _canvas(Size size) {
    Offset norm(Offset o) => Offset((o.dx / size.width).clamp(0.0, 1.0), (o.dy / size.height).clamp(0.0, 1.0));
    return Semantics(
      label: 'Drawing area. Draw with your finger.',
      child: RawGestureDetector(
        gestures: {EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {})},
        child: Listener(
          onPointerDown: (e) {
            if (_pointer != null || (e.buttons & kPrimaryButton) == 0) return;
            _pointer = e.pointer;
            final p = norm(e.localPosition);
            _sketch.start(_Stroke(_color, _width), p.dx, p.dy);
          },
          onPointerMove: (e) {
            if (e.pointer != _pointer) return;
            final p = norm(e.localPosition);
            _sketch.extend(p.dx, p.dy);
          },
          onPointerUp: (e) {
            if (e.pointer == _pointer) _pointer = null;
          },
          onPointerCancel: (e) {
            if (e.pointer == _pointer) _pointer = null;
          },
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: ColoredBox(
              color: doodlePaper,
              child: CustomPaint(painter: _LivePainter(_sketch)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _swatch(int i) {
    final value = _colors[i];
    final selected = value == _color;
    void pick() => setState(() => _color = value);
    return Tooltip(
      message: _colorNames[i],
      child: Semantics(
        button: true,
        selected: selected,
        label: '${_colorNames[i]} pen',
        onTap: pick,
        excludeSemantics: true,
        child: Pressable(
          onTap: pick,
          radius: 99,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(child: Swatch(value, size: 30, selected: selected)),
          ),
        ),
      ),
    );
  }

  Widget _brush(int i) {
    final c = context.c;
    final width = _widths[i];
    final selected = width == _width;
    final label = '${_widthNames[i]} brush';
    void pick() => setState(() => _width = width);
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        onTap: pick,
        excludeSemantics: true,
        child: Pressable(
          onTap: pick,
          radius: 12,
          child: AnimatedContainer(
            duration: Motion.fast,
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? c.soft : c.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? c.accent : c.line, width: selected ? 1.5 : 1),
            ),
            child: Container(
              width: width + 4,
              height: width + 4,
              decoration: BoxDecoration(
                color: Color(_color),
                shape: BoxShape.circle,
                border: Border.all(color: c.ink.withValues(alpha: 0.14)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final name = store.partnerFirst;
    final sent = store.sorted(Kind.doodle);
    return AppPage(
      title: 'Draw and send',
      intro: store.paired ? 'Draw something for $name. It shows up on their Home screen.' : 'Draw something for $name. They see it once you are paired.',
      maxWidth: 600,
      bottom: ListenableBuilder(
        listenable: _sketch,
        builder: (context, _) => PrimaryButton(label: 'Send to $name', icon: Icons.send_rounded, onPressed: _sketch.isEmpty ? null : _send),
      ),
      children: [
        Panel(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, box) {
                  final tallest = math.max(180.0, MediaQuery.sizeOf(context).height * 0.5);
                  final width = math.min(box.maxWidth, tallest * 4 / 3);
                  final size = Size(width, width * 3 / 4);
                  return Center(
                    child: Container(
                      width: size.width,
                      height: size.height,
                      foregroundDecoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.line),
                      ),
                      child: ClipRRect(borderRadius: BorderRadius.circular(12), child: _canvas(size)),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              Wrap(alignment: WrapAlignment.center, children: [for (var i = 0; i < _colors.length; i++) _swatch(i)]),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (var i = 0; i < _widths.length; i++) ...[if (i > 0) const SizedBox(width: 6), _brush(i)],
                  const Spacer(),
                  ListenableBuilder(
                    listenable: _sketch,
                    builder: (context, _) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RoundButton(icon: Icons.undo_rounded, tooltip: 'Undo', size: 44, onTap: _sketch.isEmpty ? null : _sketch.undo),
                        const SizedBox(width: 8),
                        RoundButton(icon: Icons.delete_sweep_outlined, tooltip: 'Clear drawing', size: 44, onTap: _sketch.isEmpty ? null : _sketch.clear),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Section(
          title: 'Drawings',
          subtitle: sent.isEmpty ? null : 'Shared between you and $name. Tap one to see it bigger.',
          child: sent.isEmpty
              ? Panel(
                  child: Row(
                    children: [
                      const IconSquare(Icons.draw_outlined, size: 36),
                      const SizedBox(width: 12),
                      Expanded(child: Text('Drawings you send and get from $name show up here.', style: context.tt.bodySmall)),
                    ],
                  ),
                )
              : SizedBox(
                  height: 104,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: sent.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final item = sent[i];
                      final mine = store.isMine(item);
                      final when = ago(item.createdAt);
                      return Semantics(
                        button: true,
                        label: mine ? 'Your drawing, $when' : '$name\'s drawing, $when',
                        onTap: () => _view(item),
                        excludeSemantics: true,
                        child: Pressable(
                          onTap: () => _view(item),
                          radius: 14,
                          child: SizedBox(
                            width: 138,
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: Container(
                                    clipBehavior: Clip.antiAlias,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: c.line),
                                    ),
                                    child: DoodleView(item: item),
                                  ),
                                ),
                                Positioned(left: 6, bottom: 6, child: PersonAvatar(me: mine, size: 24)),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
