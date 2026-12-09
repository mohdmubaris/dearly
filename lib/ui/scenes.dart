import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/dates.dart';
import 'anim.dart';
import 'art.dart';
import 'style.dart';

class Spot {
  const Spot(this.angle, this.reach, this.size, this.child);

  final double angle;
  final double reach;
  final double size;
  final Widget child;
}

class Cluster extends StatelessWidget {
  const Cluster({super.key, required this.center, required this.spots, this.size = 300});

  final Widget center;
  final List<Spot> spots;
  final double size;

  @override
  Widget build(BuildContext context) {
    final half = size / 2;
    final scale = size / 300;
    final still = Motion.off(context);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, s) in spots.indexed)
            Positioned(
              left: half + math.cos(s.angle * math.pi / 180) * s.reach * half - s.size * scale / 2,
              top: half + math.sin(s.angle * math.pi / 180) * s.reach * half - s.size * scale / 2,
              width: s.size * scale,
              height: s.size * scale,
              child: PopIn(
                order: i + 1,
                still: still,
                from: Offset(-math.cos(s.angle * math.pi / 180) * s.reach * half * 0.45, -math.sin(s.angle * math.pi / 180) * s.reach * half * 0.45),
                child: Drift(seed: i, still: still, child: s.child),
              ),
            ),
          Center(
            child: PopIn(order: 0, still: still, child: center),
          ),
        ],
      ),
    );
  }
}

class Drift extends StatelessWidget {
  const Drift({super.key, required this.seed, required this.child, this.still = false, this.reach = 4});

  final int seed;
  final Widget child;
  final bool still;
  final double reach;

  @override
  Widget build(BuildContext context) {
    if (still) return child;
    final phase = seed * 1.7;
    return Looping(
      duration: Duration(milliseconds: 4600 + (seed % 5) * 530),
      builder: (context, t, child) {
        final a = t * 2 * math.pi + phase;
        return Transform.translate(
          offset: Offset(math.cos(a) * reach * 0.6, math.sin(a) * reach),
          child: Transform.rotate(angle: math.sin(a + 0.8) * 0.025, child: child),
        );
      },
      child: child,
    );
  }
}

class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.order, required this.child, this.still = false, this.from = Offset.zero});

  final int order;
  final Widget child;
  final bool still;
  final Offset from;

  @override
  Widget build(BuildContext context) {
    if (still) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 950),
      curve: Interval(math.min(0.55, order * 0.045), 1, curve: Curves.easeOutBack),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: from * (1 - t),
          child: Transform.scale(scale: 0.55 + 0.45 * t, child: child),
        ),
      ),
      child: child,
    );
  }
}

BoxDecoration _tileDecoration(Palette c, double side, {Color? color}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(side * 0.3),
  border: Border.all(color: c.dark ? Colors.white.withValues(alpha: 0.12) : Colors.white, width: 2.5),
  boxShadow: [
    BoxShadow(
      color: Colors.black.withValues(alpha: c.dark ? 0.3 : 0.08),
      blurRadius: 14,
      offset: const Offset(0, 6),
    ),
  ],
);

class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, required this.tone, this.turn = 0});

  final IconData icon;
  final Color tone;
  final double turn;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return LayoutBuilder(
      builder: (context, box) {
        final side = box.maxWidth;
        return Transform.rotate(
          angle: turn,
          child: Container(
            decoration: _tileDecoration(c, side, color: pastel(c, tone)),
            child: Icon(icon, size: side * 0.44, color: c.ink.withValues(alpha: 0.8)),
          ),
        );
      },
    );
  }
}

class ArtChip extends StatelessWidget {
  const ArtChip({super.key, required this.seed, this.turn = 0});

  final int seed;
  final double turn;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return LayoutBuilder(
      builder: (context, box) {
        final side = box.maxWidth;
        return Transform.rotate(
          angle: turn,
          child: Container(
            decoration: _tileDecoration(c, side),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(side * 0.3 - 2.5),
              child: Shape(seed: seed, mist: false),
            ),
          ),
        );
      },
    );
  }
}

class PhoneMock extends StatelessWidget {
  const PhoneMock({super.key, required this.notes, this.width = 200});

  final List<(Widget, String, String)> notes;
  final double width;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final height = width * 1.34;
    final now = DateTime.now();
    final frame = c.dark ? const Color(0xFF2B2730) : Colors.white;
    final top = c.shift(0, lightness: c.dark ? 0.42 : 0.8, saturation: 0.7);
    final middle = c.shift(-40, lightness: c.dark ? 0.3 : 0.9, saturation: 0.6);
    return SizedBox(
      width: width + 56,
      height: height,
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
          stops: [0, 0.7, 1],
        ).createShader(rect),
        child: Stack(
          children: [
            Positioned(
              left: 28,
              right: 28,
              top: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: frame,
                  borderRadius: BorderRadius.circular(38),
                  border: Border.all(color: c.dark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFE9E6EC)),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(31),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [top, middle, paperOf(c)],
                        stops: const [0, 0.5, 1],
                      ),
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 9),
                        Container(
                          width: width * 0.3,
                          height: 17,
                          decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(99)),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          '${weekday(now)}, ${shortDate(now)}',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontSize: 11.5, fontWeight: FontWeight.w500),
                        ),
                        Text(
                          '9:41',
                          style: TextStyle(color: Colors.white, fontSize: width * 0.24, fontWeight: FontWeight.w600, height: 1.05, letterSpacing: -1.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            for (final (i, (lead, title, body)) in notes.indexed)
              Positioned(
                left: 4,
                right: 4,
                top: height * 0.42 + i * 64,
                child: _Note(lead: lead, title: title, body: body),
              ),
          ],
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.lead, required this.title, required this.body});

  final Widget lead;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 12, 9),
      decoration: BoxDecoration(
        color: c.dark ? c.surface.withValues(alpha: 0.96) : Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.dark ? 0.35 : 0.09),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox.square(dimension: 32, child: lead),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.labelLarge?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Text(body, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall?.copyWith(fontSize: 11.5)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text('now', style: context.tt.labelSmall?.copyWith(color: c.faint)),
        ],
      ),
    );
  }
}
