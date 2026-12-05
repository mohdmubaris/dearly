import 'package:material_ui/material_ui.dart';

import '../core/config.dart';
import 'motion.dart';
import 'theme.dart';

class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 72, this.animated = false});

  final double size;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    Widget front = Icon(Icons.favorite_rounded, size: size * 0.52, color: Colors.white);
    Widget back = Icon(Icons.favorite_rounded, size: size * 0.36, color: Colors.white.withValues(alpha: 0.55));
    if (animated) {
      front = Beat(child: front);
      back = Beat(delay: 0.14, child: back);
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: d.gradient,
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [
          BoxShadow(
            color: d.primary.withValues(alpha: 0.38),
            blurRadius: size * 0.4,
            offset: Offset(0, size * 0.16),
            spreadRadius: -size * 0.1,
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(right: size * 0.13, top: size * 0.15, child: back),
          Positioned(left: size * 0.15, bottom: size * 0.14, child: front),
        ],
      ),
    );
  }
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 30, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      Text(AppConfig.appName, style: Fonts.display(size: size, color: color ?? context.d.ink, height: 1.1));
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Logo(size: size),
      SizedBox(width: size * 0.3),
      Wordmark(size: size * 0.82),
    ],
  );
}
