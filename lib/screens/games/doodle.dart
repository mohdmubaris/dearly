import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/dates.dart';
import '../../core/models.dart';
import '../../data/store.dart';
import '../../ui/glass.dart';
import '../../ui/motion.dart';
import '../../ui/parts.dart';
import '../../ui/theme.dart';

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
    final stroke = _Stroke(c.toInt(), w is num ? w.toDouble() : 5)
      ..points.addAll(p.whereType<num>().map((e) => e.toDouble()));
    if (stroke.points.length >= 2) out.add(stroke);
  }
  return out;
}

void _paintStrokes(Canvas canvas, Size size, List<_Stroke> strokes) {
  final scale = size.width / _reference;
  for (final s in strokes) {
    final pts = [
      for (var i = 0; i + 1 < s.points.length; i += 2) Offset(s.points[i] * size.width, s.points[i + 1] * size.height),
    ];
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
  static const _widths = [3.0, 6.0, 12.0];

  final _sketch = _Sketch();
  int _color = _colors[1];
  double _width = _widths[1];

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

  void _view(Item item) {
    final store = context.read<Store>();
    showSheet<void>(
      context,
      title: store.isMine(item) ? 'You drew this' : '${store.partnerFirst} drew this',
      builder: (c) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: ClipRRect(borderRadius: BorderRadius.circular(20), child: DoodleView(item: item)),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Text(ago(item.createdAt), style: context.tt.bodySmall)),
              if (store.isMine(item))
                SoftButton(
                  label: 'Delete',
                  icon: Icons.delete_outline_rounded,
                  color: context.d.bad,
                  onPressed: () {
                    store.remove(item);
                    Navigator.of(c).pop();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final sent = store.sorted(Kind.doodle);
    return Screen(
      title: 'Doodle',
      maxWidth: 600,
      child: LayoutBuilder(
        builder: (context, box) {
          final gallery = sent.isEmpty ? 0.0 : 132.0;
          final room = box.maxHeight - 176 - gallery - MediaQuery.paddingOf(context).bottom;
          final height = math.max(140.0, math.min((box.maxWidth - 36) * 3 / 4, room));
          final size = Size(height * 4 / 3, height);
          Offset norm(Offset o) =>
              Offset((o.dx / size.width).clamp(0.0, 1.0), (o.dy / size.height).clamp(0.0, 1.0));
          return Column(
            children: [
              const SizedBox(height: 6),
              Container(
                width: size.width,
                height: size.height,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), boxShadow: d.shadow),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: GestureDetector(
                    onPanDown: (e) {
                      final p = norm(e.localPosition);
                      _sketch.start(_Stroke(_color, _width), p.dx, p.dy);
                    },
                    onPanUpdate: (e) {
                      final p = norm(e.localPosition);
                      _sketch.extend(p.dx, p.dy);
                    },
                    child: ColoredBox(
                      color: doodlePaper,
                      child: SizedBox.expand(child: CustomPaint(painter: _LivePainter(_sketch))),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final c in _colors)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Tap(
                          onTap: () => setState(() => _color = c),
                          radius: 99,
                          child: Semantics(
                            button: true,
                            selected: c == _color,
                            label: 'Colour',
                            child: AnimatedContainer(
                              duration: Motion.fast,
                              width: 38,
                              height: 38,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: c == _color ? d.ink : Colors.transparent, width: 2),
                              ),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Color(c),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: d.ink.withValues(alpha: 0.18)),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                child: Row(
                  children: [
                    for (final w in _widths)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Tap(
                          onTap: () => setState(() => _width = w),
                          radius: 14,
                          child: AnimatedContainer(
                            duration: Motion.fast,
                            width: 42,
                            height: 48,
                            decoration: BoxDecoration(
                              color: w == _width ? d.tint : d.field,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: w == _width ? d.primary : d.line),
                            ),
                            alignment: Alignment.center,
                            child: Container(
                              width: w + 4,
                              height: w + 4,
                              decoration: BoxDecoration(color: Color(_color), shape: BoxShape.circle),
                            ),
                          ),
                        ),
                      ),
                    ListenableBuilder(
                      listenable: _sketch,
                      builder: (context, _) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconBtn(
                            icon: Icons.undo_rounded,
                            tooltip: 'Undo',
                            size: 48,
                            onTap: _sketch.isEmpty ? null : _sketch.undo,
                          ),
                          const SizedBox(width: 6),
                          IconBtn(
                            icon: Icons.delete_sweep_rounded,
                            tooltip: 'Clear',
                            size: 48,
                            onTap: _sketch.isEmpty ? null : _sketch.clear,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PrimaryButton(label: 'Send', icon: Icons.send_rounded, onPressed: _send, height: 48),
                    ),
                  ],
                ),
              ),
              if (sent.isNotEmpty) ...[
                const Spacer(),
                SizedBox(
                  height: 96,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    itemCount: sent.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, i) => Tap(
                      onTap: () => _view(sent[i]),
                      radius: 16,
                      child: SizedBox(
                        width: 128,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: d.line),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: DoodleView(item: sent[i]),
                              ),
                            ),
                            Positioned(left: 6, bottom: 6, child: PersonAvatar(me: store.isMine(sent[i]), size: 24)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 18 + MediaQuery.paddingOf(context).bottom),
              ],
            ],
          );
        },
      ),
    );
  }
}
