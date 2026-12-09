import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'style.dart';

class Motion {
  static bool reduce = false;

  static const fast = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 260);
  static const slow = Duration(milliseconds: 420);
  static const curve = Cubic(0.2, 0.8, 0.2, 1);

  static bool off(BuildContext context) => reduce || MediaQuery.maybeDisableAnimationsOf(context) == true;
}

class FadeIn extends StatefulWidget {
  const FadeIn({super.key, required this.child, this.index = 0, this.offset = 10});

  final Widget child;
  final int index;
  final double offset;

  @override
  State<FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<FadeIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 360));
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (Motion.reduce) {
      _c.value = 1;
      return;
    }
    final delay = Duration(milliseconds: 40 * widget.index.clamp(0, 8));
    if (delay == Duration.zero) {
      _c.forward();
    } else {
      _timer = Timer(delay, () {
        if (mounted) _c.forward();
      });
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
      builder: (context, child) => Opacity(
        opacity: curved.value.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, (1 - curved.value) * widget.offset), child: child),
      ),
    );
  }
}

class Looping extends StatefulWidget {
  const Looping({super.key, required this.builder, this.child, this.duration = const Duration(seconds: 2)});

  final Widget Function(BuildContext context, double t, Widget? child) builder;
  final Widget? child;
  final Duration duration;

  @override
  State<Looping> createState() => _LoopingState();
}

class _LoopingState extends State<Looping> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.off(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(animation: _c, child: widget.child, builder: (context, child) => widget.builder(context, _c.value, child));
}

class Pulse extends StatelessWidget {
  const Pulse({super.key, required this.child});

  final Widget child;

  static double _scale(double t) {
    if (t < 0.12) return 1 + 0.12 * math.sin(t / 0.12 * math.pi);
    if (t < 0.24) return 1;
    if (t < 0.36) return 1 + 0.07 * math.sin((t - 0.24) / 0.12 * math.pi);
    return 1;
  }

  @override
  Widget build(BuildContext context) => Looping(
    duration: const Duration(milliseconds: 1600),
    child: child,
    builder: (context, t, child) => Transform.scale(scale: _scale(t), child: child),
  );
}

class Loader extends StatelessWidget {
  const Loader({super.key, this.color, this.size = 7});

  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dot = color ?? context.c.accent;
    return Semantics(
      label: 'Loading',
      child: Looping(
        duration: const Duration(milliseconds: 1000),
        builder: (context, t, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: size * 0.3),
                child: Opacity(
                  opacity: 0.3 + 0.7 * math.max(0, math.sin((t - i * 0.18) * 2 * math.pi)),
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class Skeleton extends StatelessWidget {
  const Skeleton({super.key, this.width, this.height = 16, this.radius = 10});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Looping(
      duration: const Duration(milliseconds: 1400),
      builder: (context, t, _) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: Color.lerp(c.sunken, c.line, 0.5 + 0.5 * math.sin(t * 2 * math.pi)), borderRadius: BorderRadius.circular(radius)),
      ),
    );
  }
}

String groupDigits(int n) {
  final s = n.abs().toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return n < 0 ? '-$out' : out.toString();
}

class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, required this.style});

  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (Motion.off(context)) return Text(groupDigits(value), style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(groupDigits(v.round()), style: style),
    );
  }
}

class Ring extends StatelessWidget {
  const Ring({super.key, required this.progress, this.size = 46, this.stroke = 5, this.child, this.color, this.track});

  final double progress;
  final double size;
  final double stroke;
  final Widget? child;
  final Color? color;
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final target = progress.clamp(0.0, 1.0);
    Widget paint(double v) => CustomPaint(
      size: Size.square(size),
      painter: _RingPainter(v, stroke, track ?? c.sunken, color ?? c.accent),
      child: SizedBox.square(
        dimension: size,
        child: Center(child: child),
      ),
    );
    if (Motion.off(context)) return paint(target);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => paint(v),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.stroke, this.track, this.color);

  final double value;
  final double stroke;
  final Color track;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final inner = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      inner,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (value <= 0) return;
    canvas.drawArc(
      inner,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color || old.track != track;
}

class Celebrate {
  static void hearts(BuildContext context, {Offset? origin, int count = 12, IconData icon = Icons.favorite_rounded}) {
    if (Motion.off(context)) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final size = MediaQuery.sizeOf(context);
    final start = origin ?? Offset(size.width / 2, size.height * 0.6);
    final c = context.c;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: _Burst(origin: start, count: count, icon: icon, colors: [c.accent, Color.lerp(c.accent, Colors.white, 0.4)!], onDone: () => entry.remove()),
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
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  late final List<_Particle> _parts;

  @override
  void initState() {
    super.initState();
    final r = math.Random();
    _parts = List.generate(widget.count, (i) {
      final angle = -math.pi / 2 + (r.nextDouble() - 0.5) * 1.7;
      return _Particle(
        dx: math.cos(angle) * (50 + r.nextDouble() * 100),
        dy: math.sin(angle) * (110 + r.nextDouble() * 150),
        size: 14 + r.nextDouble() * 16,
        delay: r.nextDouble() * 0.2,
        color: widget.colors[i % widget.colors.length],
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
              return Positioned(
                left: widget.origin.dx + p.dx * e - p.size / 2,
                top: widget.origin.dy + p.dy * e - p.size / 2,
                child: Opacity(
                  opacity: fade.clamp(0.0, 1.0),
                  child: Icon(widget.icon, size: p.size, color: p.color),
                ),
              );
            },
          ),
      ],
    ),
  );
}

class _Particle {
  _Particle({required this.dx, required this.dy, required this.size, required this.delay, required this.color});

  final double dx;
  final double dy;
  final double size;
  final double delay;
  final Color color;
}

class Shake extends StatefulWidget {
  const Shake({super.key, required this.child, required this.trigger});

  final Widget child;
  final int trigger;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));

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
    builder: (context, child) => Transform.translate(offset: Offset(math.sin(_c.value * math.pi * 6) * 9 * (1 - _c.value), 0), child: child),
  );
}

class Bump extends StatefulWidget {
  const Bump({super.key, required this.child, required this.trigger, this.wobble = false});

  final Widget child;
  final Object? trigger;
  final bool wobble;

  @override
  State<Bump> createState() => _BumpState();
}

class _BumpState extends State<Bump> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 720));

  @override
  void didUpdateWidget(Bump old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger && !Motion.off(context)) _c.forward(from: 0);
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
    builder: (context, child) {
      final t = _c.value;
      final fade = 1 - t;
      if (widget.wobble) {
        return Transform.rotate(angle: math.sin(t * math.pi * 5) * 0.06 * fade, child: child);
      }
      final s = math.sin(t * math.pi * 3) * 0.12 * fade;
      return Transform(alignment: Alignment.bottomCenter, transform: Matrix4.diagonal3Values(1 + s, 1 - s, 1), child: child);
    },
  );
}
