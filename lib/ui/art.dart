import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'anim.dart';
import 'style.dart';

class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: c.bg),
        RepaintBoundary(
          child: Looping(
            duration: const Duration(seconds: 28),
            builder: (context, t, _) => CustomPaint(painter: _Glows(t, c.accent, c.secondary, c.dark)),
          ),
        ),
        child,
      ],
    );
  }
}

class _Glows extends CustomPainter {
  _Glows(this.t, this.primary, this.secondary, this.dark);

  final double t;
  final Color primary;
  final Color secondary;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final m = math.max(w, h);
    final a = t * 2 * math.pi;

    void orb(Offset c, double r, Color color, double alpha) {
      final rect = Rect.fromCircle(center: c, radius: r);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: alpha),
              color.withValues(alpha: alpha * 0.45),
              color.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(rect),
      );
    }

    orb(Offset(w * (0.06 + 0.10 * math.sin(a)), h * (0.02 + 0.07 * math.cos(a))), m * 0.56, primary, dark ? 0.32 : 0.26);
    orb(Offset(w * (0.98 - 0.10 * math.cos(a + 1)), h * (0.34 + 0.10 * math.sin(a + 1))), m * 0.48, secondary, dark ? 0.18 : 0.26);
    orb(Offset(w * (0.38 + 0.12 * math.sin(a + 2.4)), h * (1.03 - 0.08 * math.cos(a + 2.4))), m * 0.52, Color.lerp(primary, secondary, 0.5)!, dark ? 0.2 : 0.2);
  }

  @override
  bool shouldRepaint(_Glows old) => old.t != t || old.primary != primary || old.secondary != secondary || old.dark != dark;
}

class Grain {
  static ui.Image? image;
  static Future<void>? _loading;
  static final version = ValueNotifier<int>(0);

  static Future<void> ensure() => _loading ??= _make();

  static Future<void> _make() async {
    const n = 192;
    final random = math.Random(11);
    final pixels = Uint8List(n * n * 4);
    for (var i = 0; i < n * n; i++) {
      final v = 128 + ((random.nextDouble() - 0.5) * 255).round().clamp(-128, 127);
      pixels[i * 4] = v;
      pixels[i * 4 + 1] = v;
      pixels[i * 4 + 2] = v;
      pixels[i * 4 + 3] = 255;
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(pixels, n, n, ui.PixelFormat.rgba8888, done.complete);
    image = await done.future;
    version.value++;
  }
}

class Grainy extends StatefulWidget {
  const Grainy({super.key, required this.child, this.radius = BorderRadius.zero, this.amount = 0.22, this.circle = false});

  final Widget child;
  final BorderRadius radius;
  final double amount;
  final bool circle;

  @override
  State<Grainy> createState() => _GrainyState();
}

class _GrainyState extends State<Grainy> {
  @override
  void initState() {
    super.initState();
    if (Grain.image == null) {
      Grain.ensure();
      Grain.version.addListener(_ready);
    }
  }

  void _ready() {
    Grain.version.removeListener(_ready);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    Grain.version.removeListener(_ready);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = Grain.image;
    if (image == null || widget.amount <= 0) return widget.child;
    return CustomPaint(foregroundPainter: _GrainPainter(image, widget.radius, widget.amount, widget.circle), child: widget.child);
  }
}

class _GrainPainter extends CustomPainter {
  _GrainPainter(this.image, this.radius, this.amount, this.circle);

  final ui.Image image;
  final BorderRadius radius;
  final double amount;
  final bool circle;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.save();
    if (circle) {
      canvas.clipPath(Path()..addOval(rect));
    } else {
      canvas.clipRRect(radius.toRRect(rect));
    }
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ImageShader(image, TileMode.repeated, TileMode.repeated, Float64List.fromList(const [0.5, 0, 0, 0, 0, 0.5, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]))
        ..blendMode = BlendMode.overlay
        ..color = Color.fromRGBO(0, 0, 0, amount),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GrainPainter old) => old.image != image || old.radius != radius || old.amount != amount || old.circle != circle;
}

class Orb extends StatelessWidget {
  const Orb({super.key, this.size = 44, this.color, this.child, this.glow = true});

  final double size;
  final Color? color;
  final Widget? child;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final base = color ?? context.c.accent;
    final hsl = HSLColor.fromColor(base);
    final light = hsl.withLightness((hsl.lightness + 0.3).clamp(0.0, 0.94)).toColor();
    final warm = hsl.withHue((hsl.hue + 22) % 360).withLightness((hsl.lightness + 0.1).clamp(0.0, 0.88)).toColor();
    final deep = hsl.withLightness((hsl.lightness - 0.06).clamp(0.05, 1.0)).toColor();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.38, -0.45),
          radius: 1.05,
          colors: [Color.lerp(light, Colors.white, 0.55)!, light, warm, deep],
          stops: const [0, 0.22, 0.62, 1],
        ),
        boxShadow: glow ? [BoxShadow(color: base.withValues(alpha: 0.32), blurRadius: size * 0.42, offset: Offset(0, size * 0.12))] : null,
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}

Color moodColor(String mood) => switch (mood) {
  'loved' => const Color(0xFFFF6FB8),
  'happy' => const Color(0xFFFFC93C),
  'calm' => const Color(0xFF4FCB8E),
  'excited' => const Color(0xFFFF9045),
  'missing' => const Color(0xFFB48CF0),
  'tired' => const Color(0xFF8A90E0),
  'stressed' => const Color(0xFFF2605C),
  _ => const Color(0xFF55AAF2),
};

class FaceBlob extends StatelessWidget {
  const FaceBlob(this.mood, {super.key, this.size = 60});

  final String mood;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _Face(mood, moodColor(mood)));
}

class _Face extends CustomPainter {
  _Face(this.mood, this.color);

  final String mood;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final o = Offset(r, r);
    final hsl = HSLColor.fromColor(color);
    final deep = hsl.withLightness((hsl.lightness - 0.1).clamp(0.0, 1.0)).toColor();
    final ink = Color.lerp(color, const Color(0xFF1A1426), 0.78)!;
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
    final fill = Paint()..color = ink;
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * 0.1;
    final left = o.translate(-r * 0.32, -r * 0.18);
    final right = o.translate(r * 0.32, -r * 0.18);
    final mouth = o.translate(0, r * 0.22);

    void oval(Offset at, {double w = 0.15, double h = 0.22}) => canvas.drawOval(Rect.fromCenter(center: at, width: r * w * 2, height: r * h * 2), fill);
    void dome(Offset at) {
      final rect = Rect.fromCenter(center: at.translate(0, r * 0.05), width: r * 0.32, height: r * 0.3);
      canvas.drawArc(rect, math.pi, math.pi, true, fill);
    }

    void sleepy(Offset at) =>
        canvas.drawArc(Rect.fromCenter(center: at.translate(0, -r * 0.04), width: r * 0.3, height: r * 0.22), 0.15, math.pi - 0.3, false, line);
    void smile(double width, double depth) =>
        canvas.drawArc(Rect.fromCenter(center: mouth.translate(0, -r * 0.1), width: r * width, height: r * depth), 0.35, math.pi - 0.7, false, line);
    void frown(double width) =>
        canvas.drawArc(Rect.fromCenter(center: mouth.translate(0, r * 0.12), width: r * width, height: r * 0.3), math.pi + 0.45, math.pi - 0.9, false, line);
    void sparkle(Offset at) {
      final s = Paint()..color = Colors.white;
      canvas.drawCircle(at.translate(-r * 0.04, -r * 0.08), r * 0.05, s);
    }

    void heart(Offset at) {
      final s = r * 0.2;
      final path = Path()
        ..moveTo(at.dx, at.dy + s * 0.9)
        ..cubicTo(at.dx - s * 1.4, at.dy - s * 0.1, at.dx - s * 0.7, at.dy - s * 1.2, at.dx, at.dy - s * 0.4)
        ..cubicTo(at.dx + s * 0.7, at.dy - s * 1.2, at.dx + s * 1.4, at.dy - s * 0.1, at.dx, at.dy + s * 0.9)
        ..close();
      canvas.drawPath(path, fill);
    }

    void brows({required bool worried}) {
      final dy = -r * 0.36;
      final tilt = worried ? r * 0.08 : -r * 0.08;
      canvas.drawLine(left.translate(-r * 0.13, dy + tilt), left.translate(r * 0.12, dy - tilt), line);
      canvas.drawLine(right.translate(-r * 0.12, dy - tilt), right.translate(r * 0.13, dy + tilt), line);
    }

    switch (mood) {
      case 'loved':
        heart(left);
        heart(right);
        smile(0.5, 0.36);
      case 'happy':
        dome(left);
        dome(right);
        smile(0.62, 0.5);
      case 'calm':
        sleepy(left);
        sleepy(right);
        smile(0.36, 0.26);
      case 'excited':
        oval(left, w: 0.15, h: 0.2);
        oval(right, w: 0.15, h: 0.2);
        sparkle(left);
        sparkle(right);
        canvas.drawArc(Rect.fromCenter(center: mouth.translate(0, -r * 0.06), width: r * 0.56, height: r * 0.46), 0, math.pi, true, fill);
      case 'missing':
        oval(left, w: 0.13, h: 0.18);
        oval(right, w: 0.13, h: 0.18);
        brows(worried: true);
        canvas.drawOval(
          Rect.fromCenter(center: right.translate(r * 0.1, r * 0.3), width: r * 0.12, height: r * 0.18),
          Paint()..color = const Color(0xFF8FD3FF),
        );
        frown(0.3);
      case 'tired':
        canvas.drawLine(left.translate(-r * 0.13, 0), left.translate(r * 0.13, 0), line);
        canvas.drawLine(right.translate(-r * 0.13, 0), right.translate(r * 0.13, 0), line);
        canvas.drawOval(Rect.fromCenter(center: mouth.translate(0, -r * 0.02), width: r * 0.18, height: r * 0.22), fill);
      case 'stressed':
        oval(left, w: 0.12, h: 0.17);
        oval(right, w: 0.12, h: 0.17);
        brows(worried: false);
        final wave = Path()..moveTo(mouth.dx - r * 0.3, mouth.dy);
        for (var i = 0; i < 4; i++) {
          final x = mouth.dx - r * 0.3 + r * 0.15 * (i + 1);
          wave.lineTo(x, mouth.dy + (i.isEven ? -r * 0.07 : r * 0.07));
        }
        canvas.drawPath(wave, line..strokeJoin = StrokeJoin.round);
      default:
        oval(left, w: 0.13, h: 0.18);
        oval(right, w: 0.13, h: 0.18);
        frown(0.42);
    }
  }

  @override
  bool shouldRepaint(_Face old) => old.mood != mood || old.color != color;
}

const _vivid = <List<Color>>[
  [Color(0xFFFF4FA3), Color(0xFFFF8A3D), Color(0xFFFFD84D)],
  [Color(0xFF39C6FF), Color(0xFF2F6BFF), Color(0xFF9B6BFF)],
  [Color(0xFFFF6A5C), Color(0xFFFFA24D), Color(0xFFFFB3C7)],
  [Color(0xFFD94BFF), Color(0xFF7A45FF), Color(0xFFFF6FD8)],
  [Color(0xFF9BE15D), Color(0xFFFFE14D), Color(0xFF36D6A0)],
  [Color(0xFFFF3D6E), Color(0xFFFF9A3D), Color(0xFFB0305C)],
];

Color paperOf(Palette c) => c.dark ? c.surface : const Color(0xFFFFFBFC);

class Shape extends StatelessWidget {
  const Shape({super.key, required this.seed, this.child, this.mist = true});

  final int seed;
  final Widget? child;
  final bool mist;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _ShapePainter(seed, paperOf(context.c), mist), child: child),
  );
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.seed, this.paper, this.mist);

  final int seed;
  final Color paper;
  final bool mist;

  @override
  void paint(Canvas canvas, Size size) {
    final s = seed.abs();
    final colors = _vivid[(s * 5 + 3 + s ~/ 6) % _vivid.length];
    final w = size.width;
    final h = size.height;
    final m = math.min(w, h);
    final full = Offset.zero & size;
    canvas.drawRect(full, Paint()..color = paper);
    final shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors).createShader(full);
    final stroke = Paint()
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = m * 0.2
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, m * 0.075);
    final fill = Paint()
      ..shader = shader
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, m * 0.1);
    final center = Offset(w * 0.6, h * 0.36);
    switch (s % 6) {
      case 0:
        final ring = Rect.fromCircle(center: center, radius: m * 0.3);
        stroke
          ..shader = SweepGradient(colors: [...colors, colors.first]).createShader(ring)
          ..strokeWidth = m * 0.15;
        canvas.drawCircle(center, m * 0.3, stroke);
      case 1:
        final path = Path()
          ..moveTo(w * 0.22, h * 0.36)
          ..cubicTo(w * 0.5, h * 0.02, w * 0.98, h * 0.12, w * 0.8, h * 0.6);
        canvas.drawPath(path, stroke);
      case 2:
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(-0.55);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: m * 0.28, height: m * 0.95), Radius.circular(m * 0.14)),
          fill..maskFilter = MaskFilter.blur(BlurStyle.normal, m * 0.07),
        );
        canvas.restore();
      case 3:
        canvas.drawCircle(
          center,
          m * 0.36,
          Paint()
            ..shader = RadialGradient(
              colors: [colors[0], colors[1], colors[2].withValues(alpha: 0.6)],
              stops: const [0, 0.6, 1],
            ).createShader(Rect.fromCircle(center: center, radius: m * 0.36))
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, m * 0.12),
        );
      case 4:
        canvas.drawCircle(
          Offset(w * 0.4, h * 0.3),
          m * 0.24,
          Paint()
            ..color = colors[0]
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, m * 0.1),
        );
        canvas.drawCircle(
          Offset(w * 0.76, h * 0.5),
          m * 0.22,
          Paint()
            ..color = colors[1]
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, m * 0.1),
        );
      default:
        final path = Path()
          ..moveTo(w * 0.24, h * 0.58)
          ..lineTo(w * 0.6, h * 0.14)
          ..lineTo(w * 0.86, h * 0.5);
        canvas.drawPath(path, stroke..strokeWidth = m * 0.17);
    }
    if (mist) {
      final band = Rect.fromLTWH(0, h * 0.4, w, h * 0.6);
      canvas.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [paper.withValues(alpha: 0), paper.withValues(alpha: 0.92)],
            stops: const [0, 0.7],
          ).createShader(band),
      );
    }
  }

  @override
  bool shouldRepaint(_ShapePainter old) => old.seed != seed || old.paper != paper || old.mist != mist;
}

class MoodCloud extends StatelessWidget {
  const MoodCloud({super.key, required this.colors, this.child});

  final List<Color> colors;
  final Widget? child;

  static Shader _fade(Rect rect, {required bool across}) => LinearGradient(
    begin: across ? Alignment.centerLeft : Alignment.topCenter,
    end: across ? Alignment.centerRight : Alignment.bottomCenter,
    colors: const [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
    stops: across ? const [0, 0.14, 0.86, 1] : const [0, 0.28, 0.78, 1],
  ).createShader(rect);

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => _fade(rect, across: false),
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => _fade(rect, across: true),
              child: ClipRect(child: CustomPaint(painter: _CloudPainter(colors, context.c.dark))),
            ),
          ),
        ),
      ),
      ?child,
    ],
  );
}

class _CloudPainter extends CustomPainter {
  _CloudPainter(this.colors, this.dark);

  final List<Color> colors;
  final bool dark;

  static const _spots = [(0.3, 0.5, 0.62), (0.76, 0.36, 0.52), (0.6, 0.7, 0.56), (0.14, 0.7, 0.42)];

  @override
  void paint(Canvas canvas, Size size) {
    final big = math.max(size.width, size.height);
    for (var i = 0; i < _spots.length; i++) {
      final (x, y, r) = _spots[i];
      final base = colors[i % colors.length];
      final hsl = HSLColor.fromColor(base);
      final color = hsl.withSaturation((hsl.saturation + 0.1).clamp(0.0, 1.0)).withLightness((hsl.lightness - 0.04).clamp(0.0, 1.0)).toColor();
      final center = Offset(size.width * x, size.height * y);
      final rect = Rect.fromCircle(center: center, radius: big * r * 0.62);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              color.withValues(alpha: dark ? 0.6 : 0.85),
              color.withValues(alpha: dark ? 0.26 : 0.4),
              color.withValues(alpha: 0),
            ],
            stops: const [0, 0.5, 1],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_CloudPainter old) => old.dark != dark || !_same(old.colors, colors);

  static bool _same(List<Color> a, List<Color> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class Halo extends StatelessWidget {
  const Halo({super.key, required this.size, this.color, required this.child});

  final double size;
  final Color? color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = color ?? context.c.accent;
    Widget blob(double scale, Offset shift, double alpha) => Transform.translate(
      offset: shift * size,
      child: Container(
        width: size * scale,
        height: size * scale,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: base.withValues(alpha: alpha),
        ),
      ),
    );
    return SizedBox(
      width: size * 1.36,
      height: size * 1.36,
      child: Stack(
        alignment: Alignment.center,
        children: [blob(1.22, const Offset(0.06, -0.04), 0.16), blob(1.16, const Offset(-0.07, 0.05), 0.14), blob(1.08, const Offset(0.02, 0.07), 0.12), child],
      ),
    );
  }
}

class Pastel {
  static const blue = Color(0xFFDDF0FB);
  static const mint = Color(0xFFD5F4DB);
  static const lilac = Color(0xFFEBDDFA);
  static const lemon = Color(0xFFFBEFC2);
  static const pink = Color(0xFFFBDCE6);
  static const peach = Color(0xFFFDE2D0);
}

Color pastel(Palette c, Color tone) {
  if (!c.dark) return tone;
  final hsl = HSLColor.fromColor(tone);
  return Color.alphaBlend(hsl.withLightness(0.62).toColor().withValues(alpha: 0.2), c.surface);
}

class Bold {
  static const pink = Color(0xFFFF6FAE);
  static const purple = Color(0xFF5A3EDC);
  static const orange = Color(0xFFFF8F3A);
  static const yellow = Color(0xFFFFC233);
  static const blue = Color(0xFF3E9CF4);
  static const green = Color(0xFF2DB872);
  static const ink = Color(0xFF1C1820);

  static const cards = [pink, purple, orange, blue, ink, yellow, green];
}

final _glowOf = <Color, Color>{
  Bold.pink: const Color(0xFFFFB067),
  Bold.purple: const Color(0xFF7357EE),
  Bold.orange: const Color(0xFFFFC255),
  Bold.yellow: const Color(0xFFFFE070),
  Bold.blue: const Color(0xFF7FCFFF),
  Bold.green: const Color(0xFF6FDDA4),
  Bold.ink: const Color(0xFF3A3442),
};

Color bold(Palette c, Color tone) {
  if (!c.dark) return tone;
  if (tone == Bold.ink) return const Color(0xFF34303A);
  if (tone == _glowOf[Bold.ink]) return const Color(0xFF4A4453);
  return Color.lerp(tone, const Color(0xFF151318), 0.12)!;
}

List<Color> boldPair(Palette c, Color tone) => [bold(c, _glowOf[tone] ?? tone), bold(c, tone)];

LinearGradient boldGradient(Palette c, Color tone) => LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: boldPair(c, tone));

Color onBold(Color fill) => fill.computeLuminance() > 0.205 ? Bold.ink : Colors.white;

Color onTone(Palette c, Color tone) {
  final pair = boldPair(c, tone);
  final ink = Bold.ink.computeLuminance() + 0.05;
  double worst(bool white) => pair.map((p) => white ? 1.05 / (p.computeLuminance() + 0.05) : (p.computeLuminance() + 0.05) / ink).reduce(math.min);
  return worst(true) >= worst(false) ? Colors.white : Bold.ink;
}

class Doodle extends CustomPainter {
  Doodle({required this.seed, required this.color});

  final int seed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(10, w * 0.07)
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    switch (seed % 4) {
      case 0:
        canvas.drawCircle(Offset(w * 0.98, h * 0.02), w * 0.42, pen);
        canvas.drawCircle(Offset(w * 0.98, h * 0.02), w * 0.22, pen);
      case 1:
        canvas.drawPath(
          Path()
            ..moveTo(w * 0.3, -h * 0.1)
            ..cubicTo(w * 0.45, h * 0.35, w * 0.95, h * 0.05, w * 1.1, h * 0.55),
          pen,
        );
      case 2:
        canvas.drawArc(Rect.fromCircle(center: Offset(w * 1.02, h * 0.98), radius: w * 0.5), math.pi, math.pi / 2, false, pen);
        canvas.drawArc(Rect.fromCircle(center: Offset(w * 1.02, h * 0.98), radius: w * 0.28), math.pi, math.pi / 2, false, pen);
      default:
        canvas.drawPath(
          Path()
            ..moveTo(w * 0.55, -h * 0.05)
            ..cubicTo(w * 0.5, h * 0.3, w * 0.85, h * 0.4, w * 0.8, h * 0.18)
            ..cubicTo(w * 0.76, h * 0.02, w * 1.0, h * 0.05, w * 1.1, h * 0.3),
          pen,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(Doodle old) => old.seed != seed || old.color != color;
}

class Stripes extends CustomPainter {
  Stripes({required this.color, this.gap = 7, this.width = 2.4});

  final Color color;
  final double gap;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var x = -size.height; x < size.width + size.height; x += gap) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(Stripes old) => old.color != color || old.gap != gap || old.width != width;
}

class DashedBox extends StatelessWidget {
  const DashedBox({super.key, required this.child, this.radius = 22, this.color});

  final Widget child;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _Dashes(color ?? context.c.ink.withValues(alpha: 0.24), radius), child: child);
}

class _Dashes extends CustomPainter {
  _Dashes(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(0.75), Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 6, metric.length)), paint);
        d += 11;
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color || old.radius != radius;
}

class Rail extends CustomPainter {
  Rail({required this.color, required this.ring, required this.first, required this.last, this.dotY = 22});

  final Color color;
  final Color ring;
  final bool first;
  final bool last;
  final double dotY;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final line = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final top = first ? dotY : 0.0;
    final bottom = last ? dotY : size.height;
    for (var y = top; y < bottom; y += 7) {
      canvas.drawLine(Offset(x, y), Offset(x, math.min(y + 2.5, bottom)), line);
    }
    canvas.drawCircle(Offset(x, dotY), 7, Paint()..color = ring);
    canvas.drawCircle(Offset(x, dotY), 4.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(Rail old) => old.color != color || old.ring != ring || old.first != first || old.last != last || old.dotY != dotY;
}
