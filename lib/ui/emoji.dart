import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'anim.dart';
import 'kit.dart';

class EmojiOption {
  const EmojiOption(this.id, this.label);

  final String id;
  final String label;
}

class EmojiColor {
  const EmojiColor(this.label, this.value);

  final String label;
  final int value;

  Color get color => Color(value);
}

const emojiExpressions = <EmojiOption>[
  EmojiOption('happy', 'Happy'),
  EmojiOption('grin', 'Grin'),
  EmojiOption('laugh', 'Laugh'),
  EmojiOption('wink', 'Wink'),
  EmojiOption('tongue', 'Tongue out'),
  EmojiOption('wink_tongue', 'Cheeky wink'),
  EmojiOption('heart_eyes', 'Heart eyes'),
  EmojiOption('kiss', 'Kiss'),
  EmojiOption('blush', 'Blush'),
  EmojiOption('shy', 'Shy'),
  EmojiOption('lovestruck', 'Love-struck'),
  EmojiOption('cool', 'Cool'),
  EmojiOption('star_eyes', 'Starry eyed'),
  EmojiOption('excited', 'Excited'),
  EmojiOption('cat', 'Cat smile'),
  EmojiOption('smug', 'Smug'),
  EmojiOption('calm', 'Calm'),
  EmojiOption('thinking', 'Thinking'),
  EmojiOption('silly', 'Goofy'),
  EmojiOption('hungry', 'Hungry'),
  EmojiOption('surprised', 'Surprised'),
  EmojiOption('shocked', 'Shocked'),
  EmojiOption('sleepy', 'Sleepy'),
  EmojiOption('yawn', 'Yawn'),
  EmojiOption('tired', 'Tired'),
  EmojiOption('missing', 'Missing you'),
  EmojiOption('sad', 'Sad'),
  EmojiOption('teary', 'Teary'),
  EmojiOption('crying', 'Crying'),
  EmojiOption('worried', 'Worried'),
  EmojiOption('nervous', 'Nervous'),
  EmojiOption('pout', 'Pout'),
  EmojiOption('grumpy', 'Grumpy'),
  EmojiOption('angry', 'Angry'),
  EmojiOption('dizzy', 'Dizzy'),
  EmojiOption('sick', 'Unwell'),
  EmojiOption('hurting', 'Hurting'),
];

const emojiStyles = <EmojiOption>[EmojiOption('jelly', 'Jelly'), EmojiOption('blur', 'Soft'), EmojiOption('fuzzy', 'Fuzzy'), EmojiOption('doodle', 'Doodle')];

const emojiShapes = <EmojiOption>[
  EmojiOption('circle', 'Circle'),
  EmojiOption('diamond', 'Diamond'),
  EmojiOption('cloud', 'Cloud'),
  EmojiOption('burst', 'Burst'),
  EmojiOption('flower', 'Flower'),
  EmojiOption('ghost', 'Ghost'),
  EmojiOption('heart', 'Heart'),
  EmojiOption('squircle', 'Square'),
];

const emojiColors = <EmojiColor>[
  EmojiColor('Rose', 0xFFE8365D),
  EmojiColor('Ruby', 0xFFD42F2B),
  EmojiColor('Sunset', 0xFFD4461A),
  EmojiColor('Tangerine', 0xFFFF9045),
  EmojiColor('Sunny', 0xFFF6B52F),
  EmojiColor('Lemon', 0xFFFFC93C),
  EmojiColor('Mint', 0xFF4FCB8E),
  EmojiColor('Sky', 0xFF55AAF2),
  EmojiColor('Royal blue', 0xFF2C55D8),
  EmojiColor('Violet', 0xFF7238C4),
  EmojiColor('Lilac', 0xFF9562D6),
  EmojiColor('Lavender', 0xFFB48CF0),
  EmojiColor('Pink', 0xFFD63F86),
  EmojiColor('Bubblegum', 0xFFFF6FB8),
];

String expressionForMood(String mood) => switch (mood) {
  'loved' => 'heart_eyes',
  'happy' => 'happy',
  'calm' => 'calm',
  'excited' => 'excited',
  'missing' => 'missing',
  'tired' => 'tired',
  'stressed' => 'nervous',
  'sad' => 'sad',
  _ => 'happy',
};

String _labelIn(List<EmojiOption> all, String id) {
  for (final o in all) {
    if (o.id == id) return o.label;
  }
  return all.first.label;
}

String expressionLabel(String id) => _labelIn(emojiExpressions, id);

String styleLabel(String id) => _labelIn(emojiStyles, id);

String shapeLabel(String id) => _labelIn(emojiShapes, id);

String colorLabel(int value) {
  for (final c in emojiColors) {
    if (c.value == value) return c.label;
  }
  return 'Custom';
}

const _cheerful = ['happy', 'grin', 'blush', 'cat', 'wink', 'calm', 'tongue', 'lovestruck'];

@immutable
class AvatarLook {
  const AvatarLook({this.style = 'jelly', this.expression = 'happy', this.color = 0xFFE8365D, this.shape = 'circle'});

  factory AvatarLook.fromJson(Map<dynamic, dynamic> json) {
    String pick(Object? value, List<EmojiOption> all, String fallback) => value is String && all.any((o) => o.id == value) ? value : fallback;
    final raw = json['color'];
    int? color;
    if (raw is num) color = raw.toInt();
    if (raw is String) {
      final hex = raw.replaceFirst('#', '').replaceFirst('0x', '');
      color = int.tryParse(hex, radix: 16);
      if (color != null && hex.length <= 6) color = color | 0xFF000000;
    }
    return AvatarLook(
      style: pick(json['style'], emojiStyles, 'jelly'),
      expression: pick(json['expression'], emojiExpressions, 'happy'),
      color: (color ?? 0xFFE8365D) & 0xFFFFFFFF,
      shape: pick(json['shape'], emojiShapes, 'circle'),
    );
  }

  factory AvatarLook.seeded(String seed) {
    final key = seed.trim().toLowerCase();
    if (key.isEmpty) return const AvatarLook();
    var h = 7;
    for (final unit in key.codeUnits) {
      h = (h * 31 + unit) % 2147483647;
    }
    return AvatarLook(
      expression: _cheerful[h % _cheerful.length],
      color: emojiColors[(h ~/ 7) % emojiColors.length].value,
      shape: emojiShapes[(h ~/ 101) % emojiShapes.length].id,
    );
  }

  static AvatarLook of(Item? profile, String fallbackName) {
    final saved = profile?.map('look') ?? const <String, dynamic>{};
    if (saved.isNotEmpty) return AvatarLook.fromJson(saved);
    final name = fallbackName.trim();
    if (name.isNotEmpty) return AvatarLook.seeded(name);
    final own = profile?.s('name').trim() ?? '';
    return AvatarLook.seeded(own.isNotEmpty ? own : (profile?.id ?? ''));
  }

  final String style;
  final String expression;
  final int color;
  final String shape;

  Color get tone => Color(color);

  Map<String, dynamic> toJson() => {'style': style, 'expression': expression, 'color': color, 'shape': shape};

  AvatarLook copyWith({String? style, String? expression, int? color, String? shape}) =>
      AvatarLook(style: style ?? this.style, expression: expression ?? this.expression, color: color ?? this.color, shape: shape ?? this.shape);

  @override
  bool operator ==(Object other) =>
      other is AvatarLook && other.style == style && other.expression == expression && other.color == color && other.shape == shape;

  @override
  int get hashCode => Object.hash(style, expression, color, shape);

  @override
  String toString() => 'AvatarLook($style, $expression, ${color.toRadixString(16)}, $shape)';
}

class Emoji extends StatefulWidget {
  const Emoji({super.key, required this.look, this.size = 44, this.animate = true, this.onTap, this.mood, this.label});

  final AvatarLook look;
  final double size;
  final bool animate;
  final VoidCallback? onTap;
  final String? mood;
  final String? label;

  @override
  State<Emoji> createState() => _EmojiState();
}

class _EmojiState extends State<Emoji> with TickerProviderStateMixin {
  final _random = math.Random();
  AnimationController? _idle;
  late final AnimationController _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 190));
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 680));
  Timer? _timer;
  bool _squish = false;
  bool _motion = true;

  AvatarLook get _look {
    final mood = widget.mood;
    return mood == null ? widget.look : widget.look.copyWith(expression: expressionForMood(mood));
  }

  bool get _alive => widget.animate && _motion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = !Motion.off(context);
    _sync();
  }

  @override
  void didUpdateWidget(Emoji old) {
    super.didUpdateWidget(old);
    if (old.animate != widget.animate) _sync();
    if (_alive && (old.look != widget.look || old.mood != widget.mood)) {
      _squish = false;
      _pop.forward(from: 0);
    }
  }

  void _sync() {
    if (_alive) {
      final idle = _idle ??= AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 3000 + _random.nextInt(900)),
      )..value = _random.nextDouble();
      if (!idle.isAnimating) idle.repeat();
      if (_timer == null) _queueBlink();
    } else {
      _idle?.stop();
      _timer?.cancel();
      _timer = null;
      _blink.value = 0;
    }
  }

  void _queueBlink() {
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: 3000 + _random.nextInt(3000)), _doBlink);
  }

  void _doBlink() {
    if (!mounted || !_alive) {
      _timer = null;
      return;
    }
    _blink.forward(from: 0);
    if (_random.nextDouble() < 0.2) {
      _timer = Timer(const Duration(milliseconds: 300), () {
        if (!mounted || !_alive) {
          _timer = null;
          return;
        }
        _blink.forward(from: 0);
        _queueBlink();
      });
    } else {
      _queueBlink();
    }
  }

  void _tap() {
    Haptic.light();
    if (_motion) {
      _squish = true;
      _pop.forward(from: 0);
    }
    widget.onTap?.call();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _idle?.dispose();
    _blink.dispose();
    _pop.dispose();
    super.dispose();
  }

  Widget _move(Widget child) {
    final s = widget.size;
    var dy = 0.0;
    var sx = 1.0;
    var sy = 1.0;
    final idle = _idle;
    if (idle != null && _alive) {
      final w = math.sin(idle.value * math.pi * 2);
      dy += w * s * 0.022;
      sx += w * 0.016;
      sy -= w * 0.016;
    }
    final t = _pop.value;
    if (_squish) {
      final a = math.sin(t * math.pi * 3) * math.pow(1 - t, 2);
      sx += a * 0.17;
      sy -= a * 0.17;
    } else {
      final hop = t < 0.4 ? math.sin(t / 0.4 * math.pi) : 0.0;
      dy -= hop * s * 0.12;
      sy += hop * 0.06;
      sx -= hop * 0.04;
      if (t >= 0.4) {
        final l = (t - 0.4) / 0.6;
        final a = math.sin(l * math.pi * 2) * math.pow(1 - l, 2);
        sx += a * 0.15;
        sy -= a * 0.15;
      }
    }
    return Transform.translate(
      offset: Offset(0, dy),
      child: Transform(alignment: Alignment.bottomCenter, transform: Matrix4.diagonal3Values(sx, sy, 1), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final look = _look;
    final art = RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            RepaintBoundary(
              child: CustomPaint(painter: EmojiPainter(look: look, face: false)),
            ),
            AnimatedBuilder(
              animation: _blink,
              builder: (context, _) => CustomPaint(
                painter: EmojiPainter(look: look, body: false, blink: math.sin(_blink.value * math.pi)),
              ),
            ),
          ],
        ),
      ),
    );
    final idle = _idle;
    Widget moving = AnimatedBuilder(animation: idle == null ? _pop : Listenable.merge([idle, _pop]), child: art, builder: (context, child) => _move(child!));
    if (widget.onTap != null) {
      moving = MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _tap, child: moving),
      );
    }
    final label = widget.label;
    if (label == null && widget.onTap == null) return ExcludeSemantics(child: moving);
    return Semantics(
      label: label ?? expressionLabel(look.expression),
      image: widget.onTap == null,
      button: widget.onTap != null,
      excludeSemantics: true,
      onTap: widget.onTap == null ? null : _tap,
      child: moving,
    );
  }
}

class EmojiPainter extends CustomPainter {
  const EmojiPainter({required this.look, this.blink = 0, this.body = true, this.face = true});

  final AvatarLook look;
  final double blink;
  final bool body;
  final bool face;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final color = Color(look.color);
    final r = size.shortestSide / 2;
    final o = size.center(Offset.zero);
    if (body) {
      switch (look.style) {
        case 'blur':
          _blurBody(canvas, o, r, color, look.shape);
        case 'fuzzy':
          _fuzzyBody(canvas, o, r, color);
        case 'doodle':
          _doodleBody(canvas, o, r, color);
        default:
          _jellyBody(canvas, o, r, color);
      }
    }
    if (face) {
      final k = _compact(r);
      final boost = 1 + 0.2 * k;
      final (center, unit, surface) = switch (look.style) {
        'blur' => (o + _nudge(look.shape) * r, r * 0.68 * boost, _lift(color, 0.62)),
        'fuzzy' => (_fuzzyCenter(o, r).translate(0, _fuzzyRadius(r) * 0.1), _fuzzyRadius(r) * 0.98 * boost, _lift(color, 0.62)),
        'doodle' => (_doodleCenter(o, r).translate(0, _doodleRadius(r) * 0.06), _doodleRadius(r) * 0.84 * boost, _lift(color, 0.6)),
        _ => (o.translate(0, -r * 0.02), r * 0.94 * boost, color),
      };
      _Pen(canvas, center, unit, _inkFor(look.style, surface), surface, blink.clamp(0.0, 1.0)).draw(look.expression);
    }
  }

  @override
  bool shouldRepaint(EmojiPainter old) => old.look != look || old.blink != blink || old.body != body || old.face != face;
}

Future<Uint8List?> renderEmoji(AvatarLook look, {int size = 256, double blink = 0}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final pad = size * 0.07;
  canvas.translate(pad, pad);
  EmojiPainter(look: look, blink: blink).paint(canvas, Size.square(size - pad * 2));
  final picture = recorder.endRecording();
  final image = await picture.toImage(size, size);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data?.buffer.asUint8List();
}

Color _tone(Color c, {double dh = 0, double dl = 0, double ds = 0}) {
  final h = HSLColor.fromColor(c);
  var hue = (h.hue + dh) % 360;
  if (hue < 0) hue += 360;
  return h.withHue(hue).withLightness((h.lightness + dl).clamp(0.0, 1.0)).withSaturation((h.saturation + ds).clamp(0.0, 1.0)).toColor();
}

Color _lift(Color c, double min) {
  final h = HSLColor.fromColor(c);
  return h.lightness >= min ? c : h.withLightness(min).toColor();
}

Color _inkFor(String style, Color color) {
  final depth = ((0.25 - color.computeLuminance()) / 0.15).clamp(0.0, 1.0);
  return switch (style) {
    'doodle' => const Color(0xFF1C1820),
    'blur' => Color.lerp(color, const Color(0xFF1F1A44), 0.82 + 0.08 * depth)!,
    'fuzzy' => Color.lerp(color, const Color(0xFF1A1426), 0.8 + 0.1 * depth)!,
    _ => Color.lerp(color, const Color(0xFF1A1426), 0.78 + 0.11 * depth)!,
  };
}

double _compact(double r) => ((28 - r) / 15).clamp(0.0, 1.0);

Offset _fuzzyCenter(Offset o, double r) => o.translate(0, r * 0.1 * (1 - _compact(r)));

double _fuzzyRadius(double r) => r * (0.6 + 0.14 * _compact(r));

Offset _doodleCenter(Offset o, double r) => o.translate(0, r * (0.12 - 0.04 * _compact(r)));

double _doodleRadius(double r) => r * (0.82 + 0.05 * _compact(r));

Offset _nudge(String shape) => switch (shape) {
  'heart' => const Offset(0, -0.04),
  'ghost' => const Offset(0, -0.08),
  'cloud' => const Offset(0, 0.08),
  _ => Offset.zero,
};

double _strokeFactor(double u) => 0.13 - 0.055 * ((u - 14) / 30).clamp(0.0, 1.0);

MaskFilter _blur(double sigma) => MaskFilter.blur(BlurStyle.normal, math.max(sigma, 0.01));

void _jellyBody(Canvas canvas, Offset o, double r, Color color) {
  final hsl = HSLColor.fromColor(color);
  final deep = hsl.withLightness((hsl.lightness - 0.1).clamp(0.0, 1.0)).toColor();
  canvas.drawCircle(
    o.translate(0, r * 0.12),
    r * 0.86,
    Paint()
      ..color = color.withValues(alpha: 0.45)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.26),
  );
  final body = Rect.fromCircle(center: o, radius: r * 0.9);
  canvas.drawCircle(
    o,
    r * 0.9,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, 0.42),
        radius: 0.98,
        colors: [deep, color, Color.lerp(color, Colors.white, 0.5)!, Color.lerp(color, Colors.white, 0.72)!],
        stops: const [0, 0.36, 0.78, 1],
      ).createShader(body)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.035),
  );
  canvas.drawOval(
    Rect.fromCenter(center: o.translate(-r * 0.28, -r * 0.48), width: r * 0.72, height: r * 0.38),
    Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.14),
  );
  canvas.drawArc(
    Rect.fromCircle(center: o, radius: r * 0.76),
    math.pi * 0.22,
    math.pi * 0.56,
    false,
    Paint()
      ..color = Colors.white.withValues(alpha: 0.62)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.12
      ..strokeCap = StrokeCap.round
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.08),
  );
}

void _blurBody(Canvas canvas, Offset o, double r, Color color, String shape) {
  final disc = Rect.fromCircle(center: o, radius: r);
  final base = _lift(color, 0.62);
  canvas.save();
  canvas.clipPath(Path()..addOval(disc));
  canvas.drawRect(
    disc,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.45),
        radius: 1.2,
        colors: [Color.lerp(base, Colors.white, 0.86)!, Color.lerp(base, Colors.white, 0.66)!],
      ).createShader(disc),
  );
  final path = _shapePath(shape, o, r * (0.8 + 0.08 * _compact(r)));
  final bounds = path.getBounds();
  canvas.drawPath(
    path.shift(Offset(0, r * 0.08)),
    Paint()
      ..color = base.withValues(alpha: 0.5)
      ..maskFilter = _blur(r * 0.18),
  );
  canvas.drawPath(
    path,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_tone(base, dh: 18, dl: 0.12), base, _tone(base, dh: -12, dl: -0.06)],
      ).createShader(bounds)
      ..maskFilter = _blur(r * 0.07),
  );
  canvas.drawOval(
    Rect.fromCenter(center: o.translate(-r * 0.22, -r * 0.36), width: r * 0.6, height: r * 0.3),
    Paint()
      ..color = Colors.white.withValues(alpha: 0.3)
      ..maskFilter = _blur(r * 0.12),
  );
  canvas.restore();
}

Path _rounded(List<Offset> pts, double k) {
  final path = Path();
  final n = pts.length;
  for (var i = 0; i < n; i++) {
    final prev = pts[(i - 1 + n) % n];
    final cur = pts[i];
    final next = pts[(i + 1) % n];
    final a = Offset.lerp(cur, prev, k / 2)!;
    final b = Offset.lerp(cur, next, k / 2)!;
    if (i == 0) {
      path.moveTo(a.dx, a.dy);
    } else {
      path.lineTo(a.dx, a.dy);
    }
    path.quadraticBezierTo(cur.dx, cur.dy, b.dx, b.dy);
  }
  path.close();
  return path;
}

Path _heartPath(Offset c, double s) => Path()
  ..moveTo(c.dx, c.dy + s * 0.92)
  ..cubicTo(c.dx - s * 0.35, c.dy + s * 0.62, c.dx - s * 1.12, c.dy + s * 0.18, c.dx - s * 1.0, c.dy - s * 0.36)
  ..cubicTo(c.dx - s * 0.9, c.dy - s * 0.92, c.dx - s * 0.2, c.dy - s * 1.0, c.dx, c.dy - s * 0.5)
  ..cubicTo(c.dx + s * 0.2, c.dy - s * 1.0, c.dx + s * 0.9, c.dy - s * 0.92, c.dx + s * 1.0, c.dy - s * 0.36)
  ..cubicTo(c.dx + s * 1.12, c.dy + s * 0.18, c.dx + s * 0.35, c.dy + s * 0.62, c.dx, c.dy + s * 0.92)
  ..close();

Path _shapePath(String shape, Offset c, double s) {
  Offset q(double x, double y) => Offset(c.dx + x * s, c.dy + y * s);
  switch (shape) {
    case 'diamond':
      return _rounded([q(0, -0.98), q(0.98, 0), q(0, 0.98), q(-0.98, 0)], 0.42);
    case 'squircle':
      return Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: s * 1.52, height: s * 1.52), Radius.circular(s * 0.5)));
    case 'cloud':
      final path = Path();
      for (final (x, y, rr) in const [(-0.52, 0.2, 0.34), (-0.2, -0.14, 0.44), (0.26, -0.2, 0.46), (0.58, 0.16, 0.32)]) {
        path.addOval(Rect.fromCircle(center: q(x, y), radius: rr * s));
      }
      path.addRRect(RRect.fromRectAndRadius(Rect.fromPoints(q(-0.84, 0.02), q(0.88, 0.56)), Radius.circular(s * 0.27)));
      return path;
    case 'burst':
      final pts = <Offset>[];
      for (var i = 0; i < 28; i++) {
        final a = -math.pi / 2 + i * math.pi / 14;
        final rr = i.isEven ? 0.94 : 0.74;
        pts.add(q(math.cos(a) * rr, math.sin(a) * rr));
      }
      return _rounded(pts, 0.55);
    case 'flower':
      final path = Path()..addOval(Rect.fromCircle(center: c, radius: s * 0.52));
      for (var i = 0; i < 6; i++) {
        final a = -math.pi / 2 + i * math.pi / 3;
        path.addOval(Rect.fromCircle(center: q(math.cos(a) * 0.52, math.sin(a) * 0.52), radius: s * 0.4));
      }
      return path;
    case 'ghost':
      final path = Path()
        ..moveTo(q(-0.72, 0.0).dx, q(-0.72, 0.0).dy)
        ..arcToPoint(q(0.72, 0.0), radius: Radius.circular(s * 0.72))
        ..lineTo(q(0.72, 0.7).dx, q(0.72, 0.7).dy);
      const xs = [0.72, 0.24, -0.24, -0.72];
      for (var i = 0; i < 3; i++) {
        final mid = (xs[i] + xs[i + 1]) / 2;
        final ctrl = q(mid, 0.98);
        final end = q(xs[i + 1], 0.7);
        path.quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy);
      }
      return path..close();
    case 'heart':
      return _heartPath(q(0, 0.06), s * 0.94);
    default:
      return Path()..addOval(Rect.fromCircle(center: c, radius: s * 0.86));
  }
}

void _furBall(Canvas canvas, Offset c, double br, Color base, Color light, {required int seed, required int strands}) {
  final rnd = math.Random(seed);
  final fuzz = Color.lerp(base, Colors.white, 0.38)!;
  for (final (reach, width, alpha) in const [(0.2, 0.1, 0.5), (0.12, 0.07, 0.85)]) {
    final outer = Path();
    for (var i = 0; i < strands; i++) {
      final a = (i + rnd.nextDouble()) / strands * math.pi * 2;
      final len = br * reach * (0.55 + rnd.nextDouble() * 0.6);
      final bend = (rnd.nextDouble() - 0.5) * 0.3;
      final from = c + Offset(math.cos(a), math.sin(a)) * (br * 0.86);
      final to = c + Offset(math.cos(a + bend), math.sin(a + bend)) * (br * 0.92 + len);
      outer
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy);
    }
    canvas.drawPath(
      outer,
      Paint()
        ..color = fuzz.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = br * width
        ..strokeCap = StrokeCap.round
        ..maskFilter = _blur(br * 0.055),
    );
  }
  final rect = Rect.fromCircle(center: c, radius: br);
  canvas.drawCircle(
    c,
    br,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.25, -0.35),
        radius: 1.05,
        colors: [light, Color.lerp(base, Colors.white, 0.18)!, base, fuzz],
        stops: const [0, 0.38, 0.8, 1],
      ).createShader(rect)
      ..maskFilter = _blur(br * 0.05),
  );
  final inner = Path();
  for (var i = 0; i < strands; i++) {
    final a = (i + 0.5 + rnd.nextDouble() * 0.5) / strands * math.pi * 2;
    final from = c + Offset(math.cos(a), math.sin(a)) * (br * 0.8);
    final to = c + Offset(math.cos(a), math.sin(a)) * (br * (0.98 + rnd.nextDouble() * 0.08));
    inner
      ..moveTo(from.dx, from.dy)
      ..lineTo(to.dx, to.dy);
  }
  canvas.drawPath(
    inner,
    Paint()
      ..color = Color.lerp(base, Colors.white, 0.5)!.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = br * 0.05
      ..strokeCap = StrokeCap.round
      ..maskFilter = _blur(br * 0.02),
  );
}

void _fuzzyBody(Canvas canvas, Offset o, double r, Color color) {
  final c = _fuzzyCenter(o, r);
  final br = _fuzzyRadius(r);
  final base = _lift(color, 0.62);
  final light = Color.lerp(base, Colors.white, 0.6)!;
  final deep = _tone(base, dh: -6, dl: -0.14);
  canvas.drawOval(
    Rect.fromCenter(center: o.translate(0, r * 0.86), width: r * 1.0, height: r * 0.16),
    Paint()
      ..color = deep.withValues(alpha: 0.28)
      ..maskFilter = _blur(r * 0.06),
  );
  canvas.drawCircle(
    c,
    br * 1.22,
    Paint()
      ..color = base.withValues(alpha: 0.36)
      ..maskFilter = _blur(r * 0.16),
  );
  final ear = br * (0.27 - 0.05 * _compact(r));
  for (final s in const [-1.0, 1.0]) {
    _furBall(canvas, c + Offset(s * br * 0.62, -br * 0.8), ear, base, light, seed: s > 0 ? 7 : 3, strands: 18);
  }
  for (final s in const [-1.0, 1.0]) {
    canvas.drawOval(
      Rect.fromCenter(center: c + Offset(s * br * 0.42, br * 0.98), width: br * 0.48, height: br * 0.32),
      Paint()
        ..color = Color.lerp(base, deep, 0.45)!
        ..maskFilter = _blur(br * 0.03),
    );
  }
  _furBall(canvas, c, br, base, light, seed: 11, strands: r < 30 ? 48 : (r < 60 ? 96 : 140));
  canvas.drawOval(
    Rect.fromCenter(center: c + Offset(-br * 0.3, -br * 0.46), width: br * 0.8, height: br * 0.42),
    Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..maskFilter = _blur(br * 0.16),
  );
}

void _doodleBody(Canvas canvas, Offset o, double r, Color color) {
  final c = _doodleCenter(o, r);
  final cr = _doodleRadius(r);
  final base = _lift(color, 0.6);
  final rect = Rect.fromCircle(center: c, radius: cr);
  canvas.drawCircle(
    c.translate(0, cr * 0.1),
    cr * 0.9,
    Paint()
      ..color = base.withValues(alpha: 0.3)
      ..maskFilter = _blur(cr * 0.2),
  );
  canvas.save();
  canvas.clipPath(Path()..addOval(rect));
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [_tone(base, dh: -26, dl: 0.06), base, _tone(base, dh: 30, dl: 0.04)],
      ).createShader(rect),
  );
  canvas.drawCircle(
    c + Offset(cr * 0.5, -cr * 0.45),
    cr * 0.65,
    Paint()
      ..color = _tone(base, dh: 48, dl: 0.12).withValues(alpha: 0.6)
      ..maskFilter = _blur(cr * 0.3),
  );
  canvas.drawCircle(
    c + Offset(-cr * 0.55, cr * 0.5),
    cr * 0.6,
    Paint()
      ..color = _tone(base, dh: -44, dl: 0.08).withValues(alpha: 0.55)
      ..maskFilter = _blur(cr * 0.3),
  );
  canvas.drawCircle(
    c + Offset(0, cr * 1.02),
    cr * 0.62,
    Paint()
      ..color = Colors.white.withValues(alpha: 0.38)
      ..maskFilter = _blur(cr * 0.3),
  );
  canvas.restore();
  final u = cr * 0.84 * (1 + 0.2 * _compact(r));
  Offset q(double x, double y) => Offset(c.dx + x * cr, c.dy + y * cr);
  final pts = <Offset>[];
  final a = q(-0.32, -0.9);
  final b1 = q(-0.12, -1.03);
  final b2 = q(0.15, -1.07);
  final d = q(0.36, -1.05);
  for (var i = 0; i <= 20; i++) {
    final t = i / 20;
    final s = 1 - t;
    pts.add(a * (s * s * s) + b1 * (3 * s * s * t) + b2 * (3 * s * t * t) + d * (t * t * t));
  }
  final hub = q(0.36, -0.88);
  for (var i = 1; i <= 48; i++) {
    final t = i / 48;
    pts.add(hub + Offset.fromDirection(-math.pi / 2 + t * math.pi * 2.6, cr * (0.17 - 0.13 * t)));
  }
  final hair = Path()..go(pts.first);
  for (var i = 1; i < pts.length - 1; i++) {
    hair.quad(pts[i], Offset.lerp(pts[i], pts[i + 1], 0.5)!);
  }
  hair.line(pts.last);
  canvas.drawPath(
    hair,
    Paint()
      ..color = const Color(0xFF1C1820)
      ..style = PaintingStyle.stroke
      ..strokeWidth = u * _strokeFactor(u) * 1.12
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );
}

extension on Path {
  void go(Offset q) => moveTo(q.dx, q.dy);
  void line(Offset q) => lineTo(q.dx, q.dy);
  void quad(Offset c, Offset q) => quadraticBezierTo(c.dx, c.dy, q.dx, q.dy);
  void curve(Offset a, Offset b, Offset q) => cubicTo(a.dx, a.dy, b.dx, b.dy, q.dx, q.dy);
}

class _Pen {
  _Pen(this.canvas, this.o, this.u, this.ink, this.surface, this.blink) : sw = u * _strokeFactor(u), fine = u >= 22;

  final Canvas canvas;
  final Offset o;
  final double u;
  final Color ink;
  final Color surface;
  final double blink;
  final double sw;
  final bool fine;

  static const ex = 0.34;
  static const ey = -0.06;
  static const _tongue = Color(0xFFFF6F8E);
  static const _heart = Color(0xFFFF3D7F);
  static const _water = Color(0xFF7CCBFF);
  static const _anger = Color(0xFFFF4D5E);
  static const _gold = Color(0xFFFFD34E);

  Offset p(double x, double y) => Offset(o.dx + x * u, o.dy + y * u);

  Paint get line => stroke(ink);

  Paint get fill => Paint()..color = ink;

  Paint stroke(Color color, [double k = 1]) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = sw * k
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Color pop(Color accent) {
    final a = HSLColor.fromColor(accent);
    final b = HSLColor.fromColor(surface);
    var d = (a.hue - b.hue).abs();
    if (d > 180) d = 360 - d;
    return d < 30 && b.saturation > 0.25 ? Color.lerp(accent, ink, 0.42)! : accent;
  }

  void seg(double x1, double y1, double x2, double y2, [Paint? paint]) => canvas.drawLine(p(x1, y1), p(x2, y2), paint ?? line);

  void poly(List<Offset> pts, [Paint? paint]) {
    final path = Path()..go(pts.first);
    for (final q in pts.skip(1)) {
      path.line(q);
    }
    canvas.drawPath(path, paint ?? line);
  }

  void squash(double x, double y, VoidCallback draw) {
    if (blink <= 0.001) {
      draw();
      return;
    }
    final c = p(x, y);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(1, 1 - 0.82 * blink);
    canvas.translate(-c.dx, -c.dy);
    draw();
    canvas.restore();
  }

  void dot(double x, double y, {double w = 0.125, double h = 0.155, bool shine = false, bool glossy = false}) {
    final ww = math.max(w * u, sw * 1.55);
    final open = math.max(h * u, sw * 1.9);
    final hh = open + (sw - open) * blink;
    final c = p(x, y);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: ww, height: hh), Radius.circular(math.min(ww, hh) / 2)), fill);
    if ((shine || glossy) && fine && blink < 0.35) {
      final white = Paint()..color = Colors.white.withValues(alpha: 0.94);
      canvas.drawCircle(c.translate(-ww * 0.18, -hh * 0.2), ww * (glossy ? 0.27 : 0.22), white);
      if (glossy) canvas.drawCircle(c.translate(ww * 0.2, hh * 0.24), ww * 0.12, white);
    }
  }

  void closed(double x, double y, {double w = 0.24, bool up = true}) {
    final rect = Rect.fromCenter(center: p(x, y + (up ? 0.035 : -0.035)), width: w * u, height: w * u * 0.8);
    canvas.drawArc(rect, up ? math.pi + 0.2 : 0.2, math.pi - 0.4, false, line);
  }

  void squint(double x, double y, {required bool left, double s = 0.1}) {
    final d = left ? 1.0 : -1.0;
    poly([p(x - d * s, y - s * 0.85), p(x + d * s, y), p(x - d * s, y + s * 0.85)]);
  }

  void lid(double x, double y, {double tilt = 0, double w = 0.14}) {
    final hw = math.max(0.12 * u, sw * 1.6);
    final hh = math.max(0.1 * u, sw * 1.2) * (1 - blink);
    if (hh > 0.4) {
      canvas.drawArc(Rect.fromCenter(center: p(x, y), width: hw, height: hh * 2), 0, math.pi, true, fill);
    }
    seg(x - w, y - tilt, x + w, y + tilt);
  }

  void ring(double x, double y, {double s = 0.12, double px = 0, double py = 0}) {
    squash(x, y, () {
      final c = p(x, y);
      final rr = math.max(s * u, sw * 2.2);
      canvas.drawCircle(c, rr, Paint()..color = Colors.white);
      canvas.drawCircle(c, rr, stroke(ink, 0.85));
      canvas.drawCircle(c + Offset(px * rr, py * rr), math.max(rr * 0.42, sw * 0.9), fill);
    });
  }

  void heart(double x, double y, double s, {bool eye = false}) {
    void draw() {
      final c = p(x, y);
      final path = _heartPath(c, s * u);
      final tone = pop(_heart);
      canvas.drawPath(path, Paint()..color = tone);
      canvas.drawPath(path, stroke(tone, 0.45));
      if (fine && s >= 0.1) {
        canvas.drawCircle(c.translate(-s * u * 0.45, -s * u * 0.36), s * u * 0.17, Paint()..color = Colors.white.withValues(alpha: 0.8));
      }
    }

    if (eye) {
      squash(x, y, draw);
    } else {
      draw();
    }
  }

  void star(double x, double y, double s) {
    squash(x, y, () {
      final c = p(x, y);
      final outer = s * u;
      final pts = <Offset>[];
      for (var i = 0; i < 10; i++) {
        final a = -math.pi / 2 + i * math.pi / 5;
        final rr = i.isEven ? outer : outer * 0.5;
        pts.add(c + Offset(math.cos(a) * rr, math.sin(a) * rr));
      }
      final path = Path()..go(pts.first);
      for (final q in pts.skip(1)) {
        path.line(q);
      }
      path.close();
      canvas.drawPath(path, Paint()..color = pop(_gold));
      canvas.drawPath(path, stroke(ink, 0.7));
    });
  }

  void spiral(double x, double y, double s, {bool flip = false}) {
    squash(x, y, () {
      final c = p(x, y);
      final turns = fine ? 1.8 : 1.25;
      final path = Path();
      const steps = 44;
      for (var i = 0; i <= steps; i++) {
        final t = i / steps;
        final a = t * math.pi * 2 * turns * (flip ? -1 : 1);
        final rr = math.max(s * u, sw * 2.4) * (0.12 + 0.88 * t);
        final q = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
        if (i == 0) {
          path.go(q);
        } else {
          path.line(q);
        }
      }
      canvas.drawPath(path, stroke(ink, 0.68));
    });
  }

  void drop(double x, double y, double s) {
    final c = p(x, y);
    final k = math.max(s * u, sw * 1.1);
    final path = Path()
      ..moveTo(c.dx, c.dy - k * 1.5)
      ..cubicTo(c.dx + k * 0.25, c.dy - k * 0.95, c.dx + k, c.dy - k * 0.45, c.dx + k, c.dy + k * 0.15)
      ..arcToPoint(Offset(c.dx - k, c.dy + k * 0.15), radius: Radius.circular(k))
      ..cubicTo(c.dx - k, c.dy - k * 0.45, c.dx - k * 0.25, c.dy - k * 0.95, c.dx, c.dy - k * 1.5)
      ..close();
    final tone = pop(_water);
    canvas.drawPath(path, Paint()..color = tone);
    canvas.drawPath(path, stroke(Color.lerp(tone, ink, 0.5)!, 0.42));
    if (fine) {
      canvas.drawOval(
        Rect.fromCenter(center: c.translate(-k * 0.36, k * 0.02), width: k * 0.3, height: k * 0.55),
        Paint()..color = Colors.white.withValues(alpha: 0.8),
      );
    }
  }

  void stream(double x, double y0, double y1, double w) {
    final rect = Rect.fromPoints(p(x - w / 2, y0), p(x + w / 2, y1));
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(w * u / 2));
    final tone = pop(_water);
    canvas.drawRRect(
      rr,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tone, tone.withValues(alpha: 0.7)]).createShader(rect),
    );
    canvas.drawRRect(rr, stroke(Color.lerp(tone, ink, 0.45)!, 0.4));
    if (fine) seg(x - w * 0.18, y0 + 0.08, x - w * 0.18, y1 - 0.1, stroke(Colors.white.withValues(alpha: 0.75), 0.45));
  }

  void zee(double x, double y, double s) {
    final k = s / 2;
    poly([p(x - k, y - k), p(x + k, y - k), p(x - k, y + k), p(x + k, y + k)], stroke(ink, 0.72));
  }

  void sparkle(double x, double y, double s, Color color) {
    final c = p(x, y);
    final k = s * u;
    final q = k * 0.2;
    final path = Path()
      ..moveTo(c.dx, c.dy - k)
      ..quadraticBezierTo(c.dx + q, c.dy - q, c.dx + k, c.dy)
      ..quadraticBezierTo(c.dx + q, c.dy + q, c.dx, c.dy + k)
      ..quadraticBezierTo(c.dx - q, c.dy + q, c.dx - k, c.dy)
      ..quadraticBezierTo(c.dx - q, c.dy - q, c.dx, c.dy - k)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void cheeks([double strength = 0.7, bool hatch = false]) {
    final tone = Color.lerp(surface, const Color(0xFFFF4F8A), 0.62)!;
    final paint = Paint()
      ..color = tone.withValues(alpha: (0.62 * strength).clamp(0.0, 1.0))
      ..maskFilter = _blur(u * 0.05);
    for (final s in const [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: p(s * 0.54, 0.12), width: u * 0.25, height: u * 0.15), paint);
      if (hatch && fine) {
        final pen = stroke(Color.lerp(tone, ink, 0.3)!, 0.5);
        for (var i = 0; i < 3; i++) {
          final x = s * 0.54 - 0.07 + i * 0.055;
          seg(x, 0.155, x + 0.035, 0.09, pen);
        }
      }
    }
  }

  void smile(double cx, double cy, double w, double h) =>
      canvas.drawArc(Rect.fromCenter(center: p(cx, cy), width: w * u, height: h * u), 0.18, math.pi - 0.36, false, line);

  void frown(double cx, double cy, double w, double h) =>
      canvas.drawArc(Rect.fromCenter(center: p(cx, cy), width: w * u, height: h * u), math.pi + 0.22, math.pi - 0.44, false, line);

  Path _dMouth(double cx, double y, double w, double h) => Path()
    ..go(p(cx - w / 2, y))
    ..quad(p(cx, y + h * 0.14), p(cx + w / 2, y))
    ..curve(p(cx + w * 0.5, y + h * 0.7), p(cx + w * 0.3, y + h), p(cx, y + h))
    ..curve(p(cx - w * 0.3, y + h), p(cx - w * 0.5, y + h * 0.7), p(cx - w / 2, y))
    ..close();

  void _inside(Path path, double cx, double cy, double w, double h) {
    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke(ink, 0.6));
    if (h * u > sw * 1.5) {
      canvas.save();
      canvas.clipPath(path);
      canvas.drawOval(Rect.fromCenter(center: p(cx, cy), width: w * u, height: h * u), Paint()..color = _tongue);
      canvas.restore();
    }
  }

  void openMouth(double cx, double y, double w, double h) => _inside(_dMouth(cx, y, w, h), cx, y + h, w * 0.62, h * 0.72);

  void oMouth(double cx, double cy, double w, double h) {
    final path = Path()..addOval(Rect.fromCenter(center: p(cx, cy), width: w * u, height: h * u));
    _inside(path, cx, cy + h * 0.5, w * 0.8, h * 0.6);
  }

  void wail(double cx, double y, double w, double h) {
    final path = Path()
      ..go(p(cx - w / 2, y + h * 0.82))
      ..curve(p(cx - w * 0.42, y), p(cx + w * 0.42, y), p(cx + w / 2, y + h * 0.82))
      ..quad(p(cx, y + h * 1.06), p(cx - w / 2, y + h * 0.82))
      ..close();
    _inside(path, cx, y + h, w * 0.6, h * 0.6);
  }

  void wave(double cx, double cy, double w, double amp, int n) {
    final path = Path()..go(p(cx - w / 2, cy));
    final step = w / n;
    for (var i = 0; i < n; i++) {
      final x0 = cx - w / 2 + step * i;
      path.quad(p(x0 + step / 2, cy + (i.isEven ? -amp : amp) * 2), p(x0 + step, cy));
    }
    canvas.drawPath(path, line);
  }

  void zigzag(double cx, double cy, double w, double amp, int n) {
    poly([for (var i = 0; i <= n; i++) p(cx - w / 2 + w * i / n, cy + (i.isEven ? amp : -amp))]);
  }

  void catMouth(double cx, double cy, double w) {
    final hw = w / 2;
    canvas.drawArc(Rect.fromCenter(center: p(cx - hw / 2, cy), width: hw * u, height: hw * u * 0.95), 0.15, math.pi - 0.15, false, line);
    canvas.drawArc(Rect.fromCenter(center: p(cx + hw / 2, cy), width: hw * u, height: hw * u * 0.95), 0, math.pi - 0.15, false, line);
  }

  void pucker(double x, double y, double s) {
    final path = Path()
      ..go(p(x - s * 0.35, y - s))
      ..curve(p(x + s * 0.75, y - s * 1.15), p(x + s * 0.8, y - s * 0.05), p(x, y))
      ..curve(p(x + s * 0.8, y + s * 0.05), p(x + s * 0.75, y + s * 1.15), p(x - s * 0.35, y + s));
    canvas.drawPath(path, line);
  }

  void tongueOut(double cx, double top, double w, double h) {
    final k = w / 2;
    final path = Path()
      ..go(p(cx - k, top))
      ..line(p(cx - k, top + h - k))
      ..arcToPoint(p(cx + k, top + h - k), radius: Radius.circular(k * u), clockwise: false)
      ..line(p(cx + k, top))
      ..close();
    canvas.drawPath(path, Paint()..color = _tongue);
    canvas.drawPath(path, stroke(ink, 0.75));
    if (fine) seg(cx, top + 0.02, cx, top + h * 0.5, stroke(Color.lerp(_tongue, ink, 0.45)!, 0.55));
  }

  void worriedBrows({double y = -0.3, double lift = 0.06}) {
    seg(-ex - 0.12, y + lift / 2, -ex + 0.1, y - lift / 2);
    seg(ex + 0.12, y + lift / 2, ex - 0.1, y - lift / 2);
  }

  void angryBrows({double y = -0.27, double drop = 0.09}) {
    seg(-ex - 0.13, y - drop / 2, -ex + 0.1, y + drop / 2);
    seg(ex + 0.13, y - drop / 2, ex - 0.1, y + drop / 2);
  }

  void shades(double y) {
    for (final s in const [-1.0, 1.0]) {
      final rect = Rect.fromCenter(center: p(s * 0.3, y), width: u * 0.42, height: u * 0.26);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: Radius.circular(u * 0.05),
          topRight: Radius.circular(u * 0.05),
          bottomLeft: Radius.circular(u * 0.14),
          bottomRight: Radius.circular(u * 0.14),
        ),
        fill,
      );
      if (fine) seg(s * 0.3 - 0.12, y - 0.01, s * 0.3 - 0.05, y - 0.08, stroke(Colors.white.withValues(alpha: 0.7), 0.6));
    }
    seg(-0.12, y - 0.07, 0.12, y - 0.07);
  }

  void grimace(double cy, double w, double h) {
    final rr = RRect.fromRectAndRadius(Rect.fromCenter(center: p(0, cy), width: w * u, height: h * u), Radius.circular(h * u / 2));
    canvas.drawRRect(rr, Paint()..color = Colors.white);
    canvas.drawRRect(rr, line);
    seg(-w / 2 + 0.03, cy, w / 2 - 0.03, cy, stroke(ink, 0.6));
    if (fine) {
      for (final x in [-w / 6, w / 6]) {
        seg(x, cy - h / 2, x, cy + h / 2, stroke(ink, 0.6));
      }
    }
  }

  void anger(double x, double y, double s) {
    final paint = stroke(pop(_anger), 0.85);
    for (final sx in const [-1.0, 1.0]) {
      for (final sy in const [-1.0, 1.0]) {
        canvas.drawPath(
          Path()
            ..go(p(x + sx * s * 0.25, y + sy * s))
            ..quad(p(x + sx * s * 0.3, y + sy * s * 0.3), p(x + sx * s, y + sy * s * 0.25)),
          paint,
        );
      }
    }
  }

  void thermometer(double x, double y) {
    final c = p(x, y);
    final len = 0.42 * u;
    final th = math.max(0.075 * u, sw * 1.5);
    final red = pop(_anger);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(0.42);
    final tube = RRect.fromRectAndRadius(Rect.fromLTWH(0, -th / 2, len, th), Radius.circular(th / 2));
    canvas.drawRRect(tube, Paint()..color = const Color(0xFFF7F4FA));
    canvas.drawRRect(tube, stroke(ink, 0.6));
    canvas.drawLine(Offset(th * 0.4, 0), Offset(len * 0.55, 0), stroke(red, 0.7));
    canvas.drawCircle(Offset.zero, th * 0.8, Paint()..color = red);
    canvas.drawCircle(Offset.zero, th * 0.8, stroke(ink, 0.6));
    canvas.restore();
  }

  void draw(String id) {
    switch (id) {
      case 'grin':
        cheeks();
        closed(-ex, ey);
        closed(ex, ey);
        openMouth(0, 0.08, 0.38, 0.24);
      case 'laugh':
        cheeks();
        squint(-ex, ey, left: true);
        squint(ex, ey, left: false);
        openMouth(0, 0.06, 0.46, 0.32);
      case 'wink':
        cheeks();
        dot(-ex, ey);
        closed(ex, ey + 0.01, w: 0.22);
        smile(0.02, 0.1, 0.32, 0.22);
        if (fine) sparkle(0.62, -0.32, 0.07, ink.withValues(alpha: 0.5));
      case 'tongue':
        cheeks();
        dot(-ex, ey);
        dot(ex, ey);
        tongueOut(0.03, 0.16, 0.15, 0.19);
        smile(0, 0.06, 0.36, 0.2);
      case 'wink_tongue':
        cheeks();
        dot(-ex, ey);
        squint(ex, ey, left: false);
        tongueOut(-0.05, 0.16, 0.15, 0.19);
        smile(0, 0.06, 0.36, 0.2);
      case 'heart_eyes':
        cheeks(0.6);
        heart(-ex, ey, 0.15, eye: true);
        heart(ex, ey, 0.15, eye: true);
        openMouth(0, 0.11, 0.3, 0.2);
      case 'kiss':
        cheeks(0.95);
        closed(-ex, ey);
        closed(ex, ey);
        pucker(-0.03, 0.17, 0.075);
        heart(0.17, 0.1, 0.062);
      case 'blush':
        cheeks(1.2, true);
        dot(-ex, ey);
        dot(ex, ey);
        smile(0, 0.11, 0.2, 0.14);
      case 'shy':
        cheeks(1.2, true);
        dot(-ex - 0.03, ey + 0.04, h: 0.13);
        dot(ex - 0.03, ey + 0.04, h: 0.13);
        worriedBrows(y: -0.25, lift: 0.05);
        wave(-0.02, 0.18, 0.16, 0.02, 2);
      case 'lovestruck':
        cheeks(1.0);
        dot(-ex, ey, w: 0.14, h: 0.17, glossy: true);
        dot(ex, ey, w: 0.14, h: 0.17, glossy: true);
        smile(0, 0.1, 0.24, 0.16);
        heart(0.5, -0.5, 0.1);
        if (fine) heart(0.7, -0.27, 0.065);
      case 'cool':
        cheeks(0.4);
        shades(ey - 0.02);
        canvas.drawPath(
          Path()
            ..go(p(-0.08, 0.18))
            ..quad(p(0.08, 0.22), p(0.2, 0.11)),
          line,
        );
      case 'star_eyes':
        cheeks(0.6);
        star(-ex, ey, 0.17);
        star(ex, ey, 0.17);
        openMouth(0, 0.12, 0.3, 0.2);
      case 'excited':
        cheeks();
        dot(-ex, ey, w: 0.15, h: 0.19, shine: true);
        dot(ex, ey, w: 0.15, h: 0.19, shine: true);
        openMouth(0, 0.11, 0.34, 0.22);
        if (fine) {
          sparkle(-0.66, -0.36, 0.09, ink.withValues(alpha: 0.55));
          sparkle(0.68, -0.42, 0.07, ink.withValues(alpha: 0.55));
        }
      case 'cat':
        cheeks();
        dot(-ex, ey);
        dot(ex, ey);
        catMouth(0, 0.1, 0.22);
        if (fine) {
          final pen = stroke(ink, 0.5);
          for (final s in const [-1.0, 1.0]) {
            seg(s * 0.62, 0.06, s * 0.78, 0.02, pen);
            seg(s * 0.62, 0.13, s * 0.79, 0.14, pen);
          }
        }
      case 'smug':
        cheeks(0.5);
        lid(-ex, ey, tilt: -0.02);
        lid(ex, ey, tilt: 0.02);
        canvas.drawPath(
          Path()
            ..go(p(-0.12, 0.16))
            ..quad(p(0.04, 0.21), p(0.19, 0.1)),
          line,
        );
      case 'calm':
        cheeks(0.6);
        closed(-ex, ey, up: false);
        closed(ex, ey, up: false);
        smile(0, 0.11, 0.2, 0.12);
      case 'thinking':
        dot(-ex + 0.06, ey - 0.05);
        dot(ex + 0.06, ey - 0.05);
        seg(ex - 0.06, -0.32, ex + 0.15, -0.34);
        seg(-0.1, 0.18, 0.06, 0.16);
        if (fine) {
          final soft = Paint()..color = ink.withValues(alpha: 0.5);
          canvas.drawCircle(p(0.5, -0.44), u * 0.035, soft);
          canvas.drawCircle(p(0.62, -0.58), u * 0.05, soft);
        }
      case 'silly':
        cheeks(0.6);
        ring(-ex, ey, s: 0.135, px: 0.38);
        ring(ex, ey, s: 0.11, px: -0.38);
        tongueOut(0.09, 0.16, 0.14, 0.16);
        smile(0, 0.06, 0.36, 0.2);
      case 'hungry':
        cheeks(0.6);
        dot(-ex, ey - 0.02, shine: true);
        dot(ex, ey - 0.02, shine: true);
        smile(0, 0.07, 0.32, 0.2);
        final lick = Rect.fromCenter(center: p(0.12, 0.16), width: u * 0.1, height: u * 0.08);
        canvas.drawOval(lick, Paint()..color = _tongue);
        canvas.drawOval(lick, stroke(ink, 0.6));
        drop(-0.15, 0.24, 0.045);
      case 'surprised':
        dot(-ex, ey, w: 0.13, h: 0.17);
        dot(ex, ey, w: 0.13, h: 0.17);
        for (final s in const [-1.0, 1.0]) {
          canvas.drawArc(Rect.fromCenter(center: p(s * ex, -0.27), width: u * 0.2, height: u * 0.1), math.pi + 0.3, math.pi - 0.6, false, line);
        }
        canvas.drawOval(Rect.fromCenter(center: p(0, 0.2), width: u * 0.11, height: u * 0.13), line);
      case 'shocked':
        ring(-ex, ey, s: 0.14);
        ring(ex, ey, s: 0.14);
        for (final s in const [-1.0, 1.0]) {
          canvas.drawArc(Rect.fromCenter(center: p(s * ex, -0.33), width: u * 0.22, height: u * 0.1), math.pi + 0.3, math.pi - 0.6, false, line);
        }
        oMouth(0, 0.24, 0.16, 0.24);
        if (fine) {
          final pen = stroke(ink.withValues(alpha: 0.5), 0.6);
          seg(-0.12, -0.56, -0.12, -0.47, pen);
          seg(0, -0.6, 0, -0.5, pen);
          seg(0.12, -0.56, 0.12, -0.47, pen);
        }
      case 'sleepy':
        cheeks(0.4);
        closed(-ex, ey, up: false);
        closed(ex, ey, up: false);
        oMouth(0, 0.17, 0.08, 0.09);
        zee(0.46, -0.36, 0.11);
        if (fine) zee(0.64, -0.56, 0.15);
      case 'yawn':
        cheeks(0.4);
        closed(-ex, ey + 0.02, up: false, w: 0.22);
        closed(ex, ey + 0.02, up: false, w: 0.22);
        oMouth(0, 0.22, 0.22, 0.28);
        if (fine) drop(ex + 0.15, ey + 0.08, 0.035);
      case 'tired':
        seg(-ex - 0.11, ey, -ex + 0.11, ey);
        seg(ex - 0.11, ey, ex + 0.11, ey);
        if (fine) {
          final pen = stroke(ink.withValues(alpha: 0.4), 0.55);
          for (final s in const [-1.0, 1.0]) {
            canvas.drawArc(Rect.fromCenter(center: p(s * ex, ey + 0.05), width: u * 0.18, height: u * 0.08), 0.35, math.pi - 0.7, false, pen);
          }
        }
        frown(0, 0.24, 0.18, 0.07);
      case 'missing':
        dot(-ex, ey, w: 0.13, h: 0.17);
        dot(ex, ey, w: 0.13, h: 0.17);
        worriedBrows();
        frown(0, 0.25, 0.22, 0.14);
        drop(ex + 0.07, ey + 0.23, 0.05);
      case 'sad':
        dot(-ex, ey + 0.02);
        dot(ex, ey + 0.02);
        worriedBrows(y: -0.24);
        frown(0, 0.26, 0.26, 0.16);
      case 'teary':
        worriedBrows(y: -0.28, lift: 0.05);
        dot(-ex, ey, w: 0.16, h: 0.2, glossy: true);
        dot(ex, ey, w: 0.16, h: 0.2, glossy: true);
        wave(0, 0.21, 0.16, 0.02, 3);
        drop(ex + 0.03, ey + 0.22, 0.045);
      case 'crying':
        stream(-ex, ey + 0.05, 0.56, 0.1);
        stream(ex, ey + 0.05, 0.56, 0.1);
        worriedBrows(y: -0.29, lift: 0.06);
        closed(-ex, ey, w: 0.25);
        closed(ex, ey, w: 0.25);
        wail(0, 0.12, 0.3, 0.2);
      case 'worried':
        dot(-ex, ey);
        dot(ex, ey);
        worriedBrows();
        wave(0, 0.2, 0.22, 0.025, 2);
      case 'nervous':
        dot(-ex, ey, w: 0.11, h: 0.14);
        dot(ex, ey, w: 0.11, h: 0.14);
        worriedBrows(y: -0.27, lift: 0.04);
        grimace(0.19, 0.34, 0.13);
        drop(0.6, -0.34, 0.07);
      case 'pout':
        cheeks(1.0);
        angryBrows(y: -0.25, drop: 0.05);
        dot(-ex, ey + 0.01);
        dot(ex, ey + 0.01);
        frown(0, 0.23, 0.13, 0.1);
      case 'grumpy':
        lid(-ex, ey, tilt: 0.02);
        lid(ex, ey, tilt: -0.02);
        seg(-ex - 0.12, -0.25, -ex + 0.1, -0.21);
        seg(ex + 0.12, -0.25, ex - 0.1, -0.21);
        canvas.drawPath(
          Path()
            ..go(p(-0.14, 0.24))
            ..quad(p(0, 0.16), p(0.14, 0.24)),
          line,
        );
      case 'angry':
        angryBrows();
        dot(-ex, ey + 0.02);
        dot(ex, ey + 0.02);
        frown(0, 0.26, 0.28, 0.14);
        anger(0.56, -0.48, 0.13);
      case 'dizzy':
        cheeks(0.4);
        spiral(-ex, ey, 0.15);
        spiral(ex, ey, 0.15, flip: true);
        wave(0, 0.21, 0.26, 0.028, 3);
      case 'sick':
        worriedBrows(y: -0.27, lift: 0.05);
        lid(-ex, ey + 0.01);
        lid(ex, ey + 0.01);
        thermometer(0.0, 0.2);
        canvas.drawOval(Rect.fromCenter(center: p(0.0, 0.2), width: u * 0.15, height: u * 0.13), line);
        if (fine) drop(-0.6, -0.3, 0.06);
      case 'hurting':
        worriedBrows(y: -0.28, lift: 0.08);
        squint(-ex, ey, left: true);
        squint(ex, ey, left: false);
        zigzag(0, 0.2, 0.26, 0.035, 5);
        drop(-0.62, -0.3, 0.065);
      default:
        cheeks();
        dot(-ex, ey);
        dot(ex, ey);
        smile(0, 0.1, 0.3, 0.22);
    }
  }
}
