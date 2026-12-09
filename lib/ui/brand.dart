import 'package:material_ui/material_ui.dart';

import '../core/config.dart';
import 'anim.dart';
import 'art.dart';
import 'style.dart';

class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 64, this.animated = false});

  final double size;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    Widget heart = Icon(Icons.favorite_rounded, size: size * 0.4, color: Colors.white.withValues(alpha: 0.95));
    if (animated) heart = Pulse(child: heart);
    return Orb(size: size, child: heart);
  }
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 26, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    AppConfig.appName,
    style: context.tt.headlineMedium?.copyWith(
      fontSize: size,
      color: color ?? context.c.ink,
      fontWeight: FontWeight.w600,
      letterSpacing: -size * 0.02,
      height: 1.1,
    ),
  );
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Logo(size: size),
      SizedBox(width: size * 0.32),
      Wordmark(size: size * 0.7),
    ],
  );
}
