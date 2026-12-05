import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'theme.dart';

class Motion {
  static bool reduce = false;

  static const fast = Duration(milliseconds: 160);
  static const medium = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 520);
  static const curve = Cubic(0.2, 0.8, 0.2, 1);
  static const spring = Cubic(0.34, 1.56, 0.64, 1);

  static bool off(BuildContext context) => reduce || MediaQuery.maybeDisableAnimationsOf(context) == true;
}

class Entrance extends StatefulWidget {
  const Entrance({super.key, required this.child, this.index = 0, this.offset = 18, this.scale = false});

  final Widget child;
  final int index;
  final double offset;
  final bool scale;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 480));
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (Motion.reduce) {
      _c.value = 1;
    } else {
      final delay = Duration(milliseconds: 45 * widget.index.clamp(0, 12));
      if (delay == Duration.zero) {
        _c.forward();
      } else {
        _timer = Timer(delay, () {
          if (mounted) _c.forward();
        });
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _c, curve: Motion.curve);
    return AnimatedBuilder(
      animation: curved,
      child: widget.child,
      builder: (context, child) {
        final v = curved.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - v) * widget.offset),
            child: widget.scale ? Transform.scale(scale: 0.92 + 0.08 * v, child: child) : child,
          ),
        );
      },
    );
  }
}

class Loop extends StatefulWidget {
  const Loop({super.key, required this.builder, this.child, this.duration = const Duration(seconds: 3), this.reverse = false});

  final Widget Function(BuildContext context, double t, Widget? child) builder;
  final Widget? child;
  final Duration duration;
  final bool reverse;

  @override
  State<Loop> createState() => _LoopState();
}

class _LoopState extends State<Loop> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.off(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: widget.reverse);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (context, child) => widget.builder(context, _c.value, child),
  );
}

double beat(double t) {
  if (t < 0.14) return 1 + 0.16 * math.sin(t / 0.14 * math.pi);
  if (t < 0.28) return 1;
  if (t < 0.42) return 1 + 0.10 * math.sin((t - 0.28) / 0.14 * math.pi);
  return 1;
}

class Beat extends StatelessWidget {
  const Beat({super.key, required this.child, this.delay = 0});

  final Widget child;
  final double delay;

  @override
  Widget build(BuildContext context) => Loop(
    duration: const Duration(milliseconds: 1300),
    child: child,
    builder: (context, t, child) => Transform.scale(scale: beat((t + 1 - delay) % 1), child: child),
  );
}

class Floaty extends StatelessWidget {
  const Floaty({super.key, required this.child, this.distance = 6, this.seconds = 4, this.phase = 0});

  final Widget child;
  final double distance;
  final int seconds;
  final double phase;

  @override
  Widget build(BuildContext context) => Loop(
    duration: Duration(seconds: seconds),
    child: child,
    builder: (context, t, child) =>
        Transform.translate(offset: Offset(0, math.sin((t + phase) * 2 * math.pi) * distance), child: child),
  );
}

class HeartLoader extends StatelessWidget {
  const HeartLoader({super.key, this.size = 56, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.d.primary;
    return Semantics(
      label: 'Loading',
      child: SizedBox(
        width: size * 1.15,
        height: size,
        child: Stack(
          children: [
            Positioned(
              right: 0,
              top: 0,
              child: Beat(
                delay: 0.14,
                child: Icon(Icons.favorite_rounded, size: size * 0.52, color: c.withValues(alpha: 0.45)),
              ),
            ),
            Positioned(
              left: 0,
              bottom: 0,
              child: Beat(child: Icon(Icons.favorite_rounded, size: size * 0.78, color: c)),
            ),
          ],
        ),
      ),
    );
  }
}

class Dots extends StatelessWidget {
  const Dots({super.key, this.color = Colors.white, this.size = 7});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Loop(
    duration: const Duration(milliseconds: 900),
    builder: (context, t, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: EdgeInsets.symmetric(horizontal: size * 0.35),
            child: Transform.translate(
              offset: Offset(0, -math.max(0, math.sin((t - i * 0.16) * 2 * math.pi)) * size * 0.8),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            ),
          ),
      ],
    ),
  );
}

class Shimmer extends StatelessWidget {
  const Shimmer({super.key, this.width, this.height = 16, this.radius = 10});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Loop(
      duration: const Duration(milliseconds: 1400),
      builder: (context, t, _) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          gradient: LinearGradient(
            begin: Alignment(-1.6 + 3.2 * t, 0),
            end: Alignment(-0.6 + 3.2 * t, 0),
            colors: [d.line, d.line.withValues(alpha: d.dark ? 0.2 : 0.03), d.line],
          ),
        ),
      ),
    );
  }
}

class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, required this.style, this.duration = const Duration(milliseconds: 1400)});

  final int value;
  final TextStyle style;
  final Duration duration;

  static String format(int n) {
    final s = n.abs().toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return n < 0 ? '-$out' : out.toString();
  }

  @override
  Widget build(BuildContext context) {
    if (Motion.off(context)) return Text(format(value), style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(format(v.round()), style: style),
    );
  }
}

class Ring extends StatelessWidget {
  const Ring({super.key, required this.progress, this.size = 46, this.stroke = 5, this.child, this.color});

  final double progress;
  final double size;
  final double stroke;
  final Widget? child;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final target = progress.clamp(0.0, 1.0);
    Widget paint(double v) => CustomPaint(
      size: Size.square(size),
      painter: _RingPainter(v, stroke, d.line, color ?? d.primary, d.secondary),
      child: SizedBox.square(dimension: size, child: Center(child: child)),
    );
    if (Motion.off(context)) return paint(target);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => paint(v),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.stroke, this.track, this.a, this.b);

  final double value;
  final double stroke;
  final Color track;
  final Color a;
  final Color b;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inner = rect.deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(inner, 0, math.pi * 2, false, base);
    if (value <= 0) return;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 2,
        colors: [a, b, a],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(inner, -math.pi / 2, math.pi * 2 * value, false, fg);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.a != a || old.track != track;
}

class Celebrate {
  static void hearts(BuildContext context, {Offset? origin, int count = 14, IconData icon = Icons.favorite_rounded}) {
    if (Motion.off(context)) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final size = MediaQuery.sizeOf(context);
    final start = origin ?? Offset(size.width / 2, size.height * 0.62);
    final d = context.d;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: _Burst(
          origin: start,
          count: count,
          icon: icon,
          colors: [d.primary, d.secondary, Color.lerp(d.primary, Colors.white, 0.35)!],
          onDone: () => entry.remove(),
        ),
      ),
    );
    overlay.insert(entry);
  }

  static Offset centerOf(BuildContext context) {
    final box = context.findRenderObject();
    if (box is RenderBox && box.hasSize) return box.localToGlobal(box.size.center(Offset.zero));
    final size = MediaQuery.sizeOf(context);
    return Offset(size.width / 2, size.height / 2);
  }
}

class _Burst extends StatefulWidget {
  const _Burst({required this.origin, required this.count, required this.colors, required this.onDone, required this.icon});

  final Offset origin;
  final int count;
  final List<Color> colors;
  final VoidCallback onDone;
  final IconData icon;

  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final List<_Particle> _parts;

  @override
  void initState() {
    super.initState();
    final r = math.Random();
    _parts = List.generate(widget.count, (i) {
      final angle = -math.pi / 2 + (r.nextDouble() - 0.5) * 1.9;
      return _Particle(
        dx: math.cos(angle) * (60 + r.nextDouble() * 120),
        dy: math.sin(angle) * (120 + r.nextDouble() * 170),
        size: 14 + r.nextDouble() * 20,
        delay: r.nextDouble() * 0.22,
        color: widget.colors[i % widget.colors.length],
        sway: (r.nextDouble() - 0.5) * 36,
        spin: (r.nextDouble() - 0.5) * 0.8,
      );
    });
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) => Stack(
      children: [
        for (final p in _parts)
          Builder(
            builder: (context) {
              final t = ((_c.value - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
              final e = Curves.easeOutCubic.transform(t);
              final fade = t < 0.6 ? 1.0 : 1 - (t - 0.6) / 0.4;
              final pop = t < 0.2 ? Curves.easeOutBack.transform(t / 0.2) : 1.0;
              return Positioned(
                left: widget.origin.dx + p.dx * e + math.sin(t * math.pi * 2) * p.sway - p.size / 2,
                top: widget.origin.dy + p.dy * e - p.size / 2,
                child: Opacity(
                  opacity: fade.clamp(0.0, 1.0),
                  child: Transform.rotate(
                    angle: p.spin * t,
                    child: Transform.scale(
                      scale: pop,
                      child: Icon(widget.icon, size: p.size, color: p.color),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    ),
  );
}

class _Particle {
  _Particle({
    required this.dx,
    required this.dy,
    required this.size,
    required this.delay,
    required this.color,
    required this.sway,
    required this.spin,
  });

  final double dx;
  final double dy;
  final double size;
  final double delay;
  final Color color;
  final double sway;
  final double spin;
}

class Shake extends StatefulWidget {
  const Shake({super.key, required this.child, required this.trigger});

  final Widget child;
  final int trigger;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger && !Motion.reduce) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (context, child) => Transform.translate(
      offset: Offset(math.sin(_c.value * math.pi * 6) * 10 * (1 - _c.value), 0),
      child: child,
    ),
  );
}
