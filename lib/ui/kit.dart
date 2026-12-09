import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../data/store.dart';
import '../services/media.dart';
import 'anim.dart';
import 'art.dart';
import 'emoji.dart';
import 'style.dart';

class Haptic {
  static bool enabled = true;

  static void light() {
    if (enabled) HapticFeedback.selectionClick();
  }

  static void success() {
    if (enabled) HapticFeedback.mediumImpact();
  }

  static void heavy() {
    if (enabled) HapticFeedback.heavyImpact();
  }
}

const pagePad = 20.0;

bool pushed(BuildContext context) => ModalRoute.of(context)?.canPop ?? false;

double navGap(BuildContext context) => context.wide || pushed(context) ? 32 + MediaQuery.paddingOf(context).bottom : 104 + MediaQuery.paddingOf(context).bottom;

Future<T?> open<T>(BuildContext context, Widget page) => Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.radius = 16, this.haptic = true});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double radius;
  final bool haptic;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return AnimatedScale(
      scale: _down ? 0.98 : 1,
      duration: Motion.fast,
      curve: Curves.easeOut,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(widget.radius),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          hoverColor: context.c.ink.withValues(alpha: 0.03),
          mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
          onHighlightChanged: (v) {
            if (mounted) setState(() => _down = v);
          },
          onTap: widget.onTap == null
              ? null
              : () {
                  if (widget.haptic) Haptic.light();
                  widget.onTap!();
                },
          onLongPress: widget.onLongPress,
          child: widget.child,
        ),
      ),
    );
  }
}

class Frosted extends StatelessWidget {
  const Frosted({super.key, required this.child, this.radius, this.padding = EdgeInsets.zero, this.strong = false});

  final Widget child;
  final BorderRadius? radius;
  final EdgeInsetsGeometry padding;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = radius ?? BorderRadius.circular(24);
    final fill = c.dark ? c.surface.withValues(alpha: strong ? 0.86 : 0.72) : Colors.white.withValues(alpha: strong ? 0.86 : 0.7);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: c.dark ? 0.4 : 0.08),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: r,
              border: Border.all(color: c.dark ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.9)),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.onLongPress,
    this.color,
    this.borderColor,
    this.radius = 24,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget body = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? c.edge),
        boxShadow: color == null ? c.lift : null,
      ),
      child: child,
    );
    if (onTap != null || onLongPress != null) {
      body = Pressable(onTap: onTap, onLongPress: onLongPress, radius: radius, child: body);
    }
    return body;
  }
}

class AccentPanel extends StatelessWidget {
  const AccentPanel({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.onTap});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget body = Container(
      padding: padding,
      decoration: BoxDecoration(gradient: c.gradient, borderRadius: BorderRadius.circular(22)),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: c.onAccent),
        child: IconTheme.merge(
          data: IconThemeData(color: c.onAccent),
          child: child,
        ),
      ),
    );
    if (onTap != null) body = Pressable(onTap: onTap, radius: 22, child: body);
    return body;
  }
}

class IconSquare extends StatelessWidget {
  const IconSquare(this.icon, {super.key, this.color, this.size = 40, this.solid = false, this.rainbow = false});

  final IconData icon;
  final Color? color;
  final double size;
  final bool solid;
  final bool rainbow;

  static const _tones = [Bold.pink, Bold.purple, Bold.orange, Bold.blue, Bold.green, Bold.yellow];
  static const _deep = [Color(0xFFE0478F), Color(0xFF5A3EDC), Color(0xFFE2701C), Color(0xFF2B86E0), Color(0xFF1F9E5E), Color(0xFFB07A00)];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final radius = BorderRadius.circular(size * 0.32);
    if (solid) {
      final fill = color;
      return Grainy(
        radius: radius,
        amount: 0.16,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: fill == null
                ? c.gradient
                : LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(fill, Colors.white, 0.22)!, fill]),
            borderRadius: radius,
            boxShadow: [BoxShadow(color: (fill ?? c.accent).withValues(alpha: 0.3), blurRadius: size * 0.3, offset: Offset(0, size * 0.08))],
          ),
          child: Icon(icon, size: size * 0.5, color: Colors.white),
        ),
      );
    }
    if (rainbow) {
      final k = icon.codePoint % _tones.length;
      final tone = color ?? _tones[k];
      final deep = color ?? _deep[k];
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Color.alphaBlend(tone.withValues(alpha: c.dark ? 0.22 : 0.16), c.dark ? c.surface : Colors.white),
          borderRadius: radius,
        ),
        child: Icon(icon, size: size * 0.5, color: c.dark ? Color.lerp(deep, Colors.white, 0.3) : deep),
      );
    }
    final tone = color == null || color == Bold.ink ? (color == Bold.ink ? c.ink : c.accent) : color!;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tone.withValues(alpha: c.dark ? 0.2 : 0.12),
        borderRadius: radius,
      ),
      child: Icon(icon, size: size * 0.5, color: tone),
    );
  }
}

class DateTile extends StatelessWidget {
  const DateTile(this.date, {super.key, this.highlight = false});

  final DateTime date;
  final bool highlight;

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fg = highlight ? c.onAccent : c.ink;
    return Container(
      width: 44,
      height: 46,
      decoration: BoxDecoration(
        color: highlight ? null : (c.dark ? Colors.white.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.8)),
        gradient: highlight ? c.gradient : null,
        borderRadius: BorderRadius.circular(14),
        border: highlight ? null : Border.all(color: c.edge),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            _months[date.month - 1].toUpperCase(),
            style: TextStyle(fontSize: 10, height: 1.1, letterSpacing: 0.6, fontWeight: FontWeight.w700, color: highlight ? fg : c.accent),
          ),
          Text(
            '${date.day}',
            style: TextStyle(fontSize: 18, height: 1.15, fontWeight: FontWeight.w700, color: fg),
          ),
        ],
      ),
    );
  }
}

class Tile extends StatelessWidget {
  const Tile({super.key, required this.icon, required this.title, this.subtitle, this.value, this.onTap, this.solid = false, this.hot = false});

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final VoidCallback? onTap;
  final bool solid;
  final bool hot;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: onTap != null,
      label: [title, if (value != null && value!.isNotEmpty) value!].join(', '),
      excludeSemantics: true,
      child: Panel(
        padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconSquare(icon, size: 40, solid: solid),
                const SizedBox(width: 8),
                if (value != null && value!.isNotEmpty)
                  Expanded(
                    child: Text(
                      value!,
                      maxLines: 2,
                      textAlign: TextAlign.end,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.labelMedium?.copyWith(color: hot ? c.accent : c.muted, fontWeight: hot ? FontWeight.w700 : FontWeight.w600),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.tt.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(subtitle!, maxLines: 3, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class ArtTile extends StatelessWidget {
  const ArtTile({
    super.key,
    required this.title,
    required this.seed,
    this.subtitle,
    this.value,
    this.icon,
    this.onTap,
    this.hot = false,
    this.height = 172,
    this.color,
  });

  final String title;
  final int seed;
  final Color? color;
  final String? subtitle;
  final String? value;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool hot;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: onTap != null,
      label: [title, if (value != null && value!.isNotEmpty) value!].join(', '),
      excludeSemantics: true,
      child: Panel(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
        child: SizedBox(
          height: math.max(0, height - 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (icon != null) IconSquare(icon!, size: 42, color: color, rainbow: color == null),
                  const Spacer(),
                  if (value != null && value!.isNotEmpty)
                    Flexible(
                      flex: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(color: hot ? null : c.tint, gradient: hot ? c.gradient : null, borderRadius: BorderRadius.circular(99)),
                        child: Text(
                          value!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tt.labelSmall?.copyWith(color: hot ? Colors.white : c.accent),
                        ),
                      ),
                    )
                  else
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: c.edge, width: 1.4),
                      ),
                      child: Icon(Icons.arrow_outward_rounded, size: 15, color: c.muted),
                    ),
                ],
              ),
              const Spacer(),
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium?.copyWith(height: 1.2)),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall?.copyWith(height: 1.35)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class Bento extends StatelessWidget {
  const Bento({super.key, required this.items});

  final List<(double, Widget)> items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 620 ? 3 : 2;
      final cols = List.generate(columns, (_) => <Widget>[]);
      final heights = List.filled(columns, 0.0);
      for (final (height, child) in items) {
        var k = 0;
        for (var j = 1; j < columns; j++) {
          if (heights[j] < heights[k] - 0.5) k = j;
        }
        cols[k].add(
          Padding(
            padding: EdgeInsets.only(top: cols[k].isEmpty ? 0 : 12),
            child: SizedBox(height: height, child: child),
          ),
        );
        heights[k] += height + 12;
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var j = 0; j < columns; j++) ...[
            if (j > 0) const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: cols[j]),
            ),
          ],
        ],
      );
    },
  );
}

class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 620 ? 3 : 2;
      return Column(
        children: [
          for (var i = 0; i < children.length; i += columns)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < columns; j++) ...[
                      if (j > 0) const SizedBox(width: 12),
                      Expanded(child: i + j < children.length ? children[i + j] : const SizedBox.shrink()),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.size = 44, this.image, this.alt = false});

  final String name;
  final double size;
  final ImageProvider? image;
  final bool alt;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final letter = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    if (image == null) {
      return Orb(
        size: size,
        color: alt ? c.partnerTone : c.accent,
        glow: size >= 40,
        child: Text(
          letter,
          style: TextStyle(color: Colors.white, fontSize: size * 0.4, fontWeight: FontWeight.w600, height: 1),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: size > 40 ? 2.5 : 2),
        image: DecorationImage(image: image!, fit: BoxFit.cover),
      ),
    );
  }
}

class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.me, this.size = 44});

  final bool me;
  final double size;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final media = context.watch<Media>();
    final profile = me ? store.profile : store.partnerProfile;
    final name = me ? store.myName : store.partnerName;
    final photo = profile?.s('photo') ?? '';
    Uint8List? bytes;
    if (photo.isNotEmpty) {
      bytes = media.cached(photo);
      if (bytes == null) media.load(photo);
    }
    if (bytes != null) return Avatar(name: name, size: size, alt: !me, image: MemoryImage(bytes));
    return Emoji(look: AvatarLook.of(profile, name), size: size, animate: size >= 40, label: name);
  }
}

class Photo extends StatelessWidget {
  const Photo(this.id, {super.key, this.fit = BoxFit.cover, this.radius = 0});

  final String id;
  final BoxFit fit;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final media = context.watch<Media>();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: FutureBuilder<Uint8List?>(
        future: media.load(id),
        builder: (context, snap) {
          final bytes = snap.data;
          if (bytes != null) {
            return Image.memory(bytes, fit: fit, gaplessPlayback: true, width: double.infinity, height: double.infinity);
          }
          if (snap.connectionState == ConnectionState.waiting) {
            return const SizedBox.expand(child: Skeleton(height: double.infinity, radius: 0));
          }
          return ColoredBox(
            color: context.c.sunken,
            child: Center(child: Icon(Icons.image_outlined, color: context.c.faint)),
          );
        },
      ),
    );
  }
}

class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
    this.size = 42,
    this.filled = false,
    this.plain = false,
    this.color,
    this.badge = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double size;
  final bool filled;
  final bool plain;
  final Color? color;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fg = filled ? c.onAccent : (color ?? c.ink);
    Widget body = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: filled ? null : (plain ? Colors.transparent : c.glass),
        gradient: filled ? c.gradient : null,
        shape: BoxShape.circle,
        border: filled || plain ? null : Border.all(color: c.dark ? Colors.white.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.95)),
      ),
      child: Icon(icon, size: size * 0.48, color: onTap == null ? fg.withValues(alpha: 0.35) : fg),
    );
    if (badge) {
      body = Stack(
        clipBehavior: Clip.none,
        children: [
          body,
          Positioned(
            right: 1,
            top: 1,
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: c.accent,
                shape: BoxShape.circle,
                border: Border.all(color: c.bg, width: 2),
              ),
            ),
          ),
        ],
      );
    }
    body = Pressable(onTap: onTap, radius: size, child: body);
    if (tooltip != null) {
      body = Tooltip(
        message: tooltip!,
        child: Semantics(button: true, label: tooltip, child: body),
      );
    }
    return body;
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
    this.danger = false,
    this.height = 52,
    this.dark = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool expand;
  final bool danger;
  final double height;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final enabled = onPressed != null && !loading;
    final bg = danger ? c.bad : (dark ? (c.dark ? Colors.white : const Color(0xFF151318)) : c.button);
    final fg = danger ? Colors.white : (dark ? (c.dark ? const Color(0xFF151318) : Colors.white) : c.onButton);
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: enabled ? onPressed : null,
        radius: 99,
        child: AnimatedOpacity(
          duration: Motion.fast,
          opacity: enabled || loading ? 1 : 0.45,
          child: Grainy(
            radius: BorderRadius.circular(99),
            amount: danger || dark ? 0 : 0.2,
            child: Container(
              height: height,
              width: expand ? double.infinity : null,
              padding: const EdgeInsets.symmetric(horizontal: 22),
              decoration: BoxDecoration(
                color: danger || dark ? bg : null,
                gradient: danger || dark ? null : c.gradient,
                borderRadius: BorderRadius.circular(99),
                boxShadow: enabled
                    ? [BoxShadow(color: (danger || dark ? bg : c.accent).withValues(alpha: 0.4), blurRadius: 22, offset: const Offset(0, 10), spreadRadius: -8)]
                    : null,
              ),
              alignment: Alignment.center,
              child: loading
                  ? Loader(color: fg)
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[Icon(icon, color: fg, size: 20), const SizedBox(width: 8)],
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.tt.labelLarge?.copyWith(color: fg),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({super.key, required this.label, this.onPressed, this.icon, this.expand = true, this.height = 52, this.color});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fg = color ?? c.ink;
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onPressed,
        radius: 99,
        child: Opacity(
          opacity: onPressed == null ? 0.45 : 1,
          child: Container(
            height: height,
            width: expand ? double.infinity : null,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
              color: c.glass,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: c.dark ? Colors.white.withValues(alpha: 0.12) : c.edge),
            ),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, color: fg, size: 20), const SizedBox(width: 8)],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.labelLarge?.copyWith(color: fg),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class QuietButton extends StatelessWidget {
  const QuietButton({super.key, required this.label, this.onPressed, this.icon, this.color});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? context.c.accent;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: fg,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 6)],
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }
}

class HeartRefresh extends StatefulWidget {
  const HeartRefresh({super.key, required this.child, this.onRefresh});

  final Widget child;
  final Future<void> Function()? onRefresh;

  @override
  State<HeartRefresh> createState() => _HeartRefreshState();
}

class _HeartRefreshState extends State<HeartRefresh> with SingleTickerProviderStateMixin {
  static const _reach = 86.0;
  late final AnimationController _beat = AnimationController(vsync: this, duration: const Duration(milliseconds: 820));
  double _pull = 0;
  bool _busy = false;
  bool _armed = false;

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final action = widget.onRefresh;
    if (action == null || _busy) return;
    setState(() => _busy = true);
    Haptic.light();
    _beat.repeat();
    final started = DateTime.now();
    try {
      await action();
    } catch (_) {}
    final spent = DateTime.now().difference(started);
    if (spent < const Duration(milliseconds: 1100)) await Future<void>.delayed(const Duration(milliseconds: 1100) - spent);
    if (!mounted) return;
    _beat.stop();
    setState(() {
      _busy = false;
      _pull = 0;
    });
  }

  bool _onScroll(ScrollNotification n) {
    if (widget.onRefresh == null || n.depth != 0) return false;
    if (n is ScrollUpdateNotification) {
      final pull = (-n.metrics.pixels).clamp(0.0, 200.0);
      if (pull != _pull) setState(() => _pull = pull);
      if (n.dragDetails != null) {
        final armed = pull >= _reach;
        if (armed && !_armed) Haptic.light();
        _armed = armed;
      } else if (_armed) {
        _armed = false;
        _run();
      }
    } else if (n is ScrollEndNotification) {
      if (_armed) {
        _armed = false;
        _run();
      }
      if (!_busy && _pull != 0) setState(() => _pull = 0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onRefresh == null) return widget.child;
    final c = context.c;
    final shown = _busy ? 1.0 : (_pull / _reach).clamp(0.0, 1.0);
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Stack(
        children: [
          widget.child,
          Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: AnimatedOpacity(
                  duration: Motion.fast,
                  opacity: shown <= 0.05 ? 0 : 1,
                  child: AnimatedBuilder(
                    animation: _beat,
                    builder: (context, child) {
                      final t = _beat.value;
                      final thump = _busy
                          ? (t < 0.15
                                ? t / 0.15
                                : (t < 0.3 ? 1 - (t - 0.15) / 0.15 : (t < 0.45 ? (t - 0.3) / 0.15 * 0.6 : (t < 0.6 ? 0.6 - (t - 0.45) / 0.15 * 0.6 : 0))))
                          : 0.0;
                      final scale = (0.4 + 0.6 * shown) * (1 + 0.22 * thump);
                      return Transform.scale(scale: scale, child: child);
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.surface,
                        border: Border.all(color: c.edge),
                        boxShadow: c.lift,
                      ),
                      child: Icon(Icons.favorite_rounded, color: c.accent, size: 22),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class TabScreen extends StatelessWidget {
  const TabScreen({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.actions = const [],
    this.top,
    this.fab,
    this.maxWidth = 760,
    this.leading,
    this.kicker,
    this.onRefresh,
  });

  final String title;
  final String? kicker;
  final Future<void> Function()? onRefresh;
  final String? subtitle;
  final List<Widget> children;
  final List<Widget> actions;
  final Widget? top;
  final Widget? fab;
  final double maxWidth;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final gap = navGap(context);
    final back =
        leading ?? (pushed(context) ? RoundButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onTap: () => Navigator.of(context).maybePop()) : null);
    final header = Row(
      children: [
        if (back != null) ...[back, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (kicker != null && kicker!.isNotEmpty)
                Text(kicker!, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall?.copyWith(fontSize: 13.5)),
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.headlineMedium),
              if (subtitle != null && subtitle!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
                ),
            ],
          ),
        ),
        for (final a in actions) ...[const SizedBox(width: 8), a],
      ],
    );
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Stack(
            children: [
              HeartRefresh(
                onRefresh: onRefresh,
                child: ListView(
                  physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                  padding: EdgeInsets.fromLTRB(pagePad - 4, 0, pagePad - 4, gap + (fab == null ? 0 : 64)),
                  children: [
                    Padding(padding: const EdgeInsets.fromLTRB(4, 14, 0, 16), child: header),
                    if (top != null) Padding(padding: const EdgeInsets.only(bottom: 14), child: top),
                    for (var i = 0; i < children.length; i++) FadeIn(index: i, child: children[i]),
                  ],
                ),
              ),
              if (fab != null) Positioned(right: pagePad, bottom: gap - 8, child: fab!),
            ],
          ),
        ),
      ),
    );
  }
}

class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    this.title,
    this.intro,
    this.children,
    this.child,
    this.actions = const [],
    this.bottom,
    this.floating,
    this.maxWidth = 680,
    this.titleWidget,
  }) : assert(children != null || child != null);

  final String? title;
  final String? intro;
  final List<Widget>? children;
  final Widget? child;
  final List<Widget> actions;
  final Widget? bottom;
  final Widget? floating;
  final double maxWidth;
  final Widget? titleWidget;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final canPop = Navigator.of(context).canPop();
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final Widget content =
        child ??
        ListView(
          padding: EdgeInsets.fromLTRB(pagePad, 4, pagePad, (bottom == null ? 32 : 16) + (bottom == null ? safeBottom : 0)),
          children: [
            if (intro != null && intro!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Text(intro!, style: context.tt.bodyMedium?.copyWith(color: c.muted)),
              ),
            ...children!,
          ],
        );
    return Scaffold(
      backgroundColor: c.bg,
      floatingActionButton: floating,
      body: Backdrop(
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    child: Row(
                      children: [
                        if (canPop)
                          RoundButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onTap: () => Navigator.of(context).maybePop())
                        else
                          const SizedBox(width: 6),
                        const SizedBox(width: 12),
                        Expanded(
                          child: titleWidget ?? Text(title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleLarge),
                        ),
                        for (final a in actions) ...[const SizedBox(width: 8), a],
                      ],
                    ),
                  ),
                  Expanded(child: content),
                  if (bottom != null)
                    Container(
                      decoration: BoxDecoration(
                        color: c.glass,
                        border: Border(top: BorderSide(color: c.edge)),
                      ),
                      padding: EdgeInsets.fromLTRB(pagePad, 12, pagePad, 12 + safeBottom),
                      child: bottom,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Section extends StatelessWidget {
  const Section({super.key, required this.title, required this.child, this.subtitle, this.action, this.onAction, this.top = 26});

  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;
  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 10),
          child: Row(
            crossAxisAlignment: subtitle == null || subtitle!.isEmpty ? CrossAxisAlignment.center : CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.toUpperCase(),
                      style: context.tt.labelSmall?.copyWith(color: context.c.muted, letterSpacing: 1.1, fontWeight: FontWeight.w500),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(subtitle!, style: context.tt.bodySmall),
                      ),
                  ],
                ),
              ),
              if (action != null) QuietButton(label: action!, onPressed: onAction),
            ],
          ),
        ),
        child,
      ],
    ),
  );
}

class RowGroup extends StatelessWidget {
  const RowGroup({super.key, required this.children, this.indent = 56});

  final List<Widget> children;
  final double indent;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.glass,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.edge),
        boxShadow: c.lift,
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) Divider(height: 1, indent: indent, color: c.line), children[i]],
        ],
      ),
    );
  }
}

class RowItem extends StatelessWidget {
  const RowItem({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.iconColor,
    this.leading,
    this.trailing,
    this.value,
    this.onTap,
    this.onLongPress,
    this.danger = false,
    this.chevron,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Color? iconColor;
  final Widget? leading;
  final Widget? trailing;
  final String? value;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool danger;
  final bool? chevron;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final showChevron = chevron ?? (onTap != null && trailing == null);
    final lead =
        leading ??
        (icon == null ? null : SizedBox(width: 28, child: Icon(icon, size: 22, color: danger ? c.bad : (iconColor ?? c.ink.withValues(alpha: 0.82)))));
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          if (lead != null) ...[lead, const SizedBox(width: 14)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.titleSmall?.copyWith(color: danger ? c.bad : null),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, maxLines: 3, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
                  ),
              ],
            ),
          ),
          if (value != null && value!.isNotEmpty) ...[
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                value!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: context.tt.bodyMedium?.copyWith(color: c.muted),
              ),
            ),
          ],
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          if (showChevron) ...[const SizedBox(width: 6), Icon(Icons.chevron_right_rounded, size: 22, color: c.faint)],
        ],
      ),
    );
    if (onTap == null && onLongPress == null) return body;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                Haptic.light();
                onTap!();
              },
        onLongPress: onLongPress,
        highlightColor: c.ink.withValues(alpha: 0.04),
        splashFactory: NoSplash.splashFactory,
        child: body,
      ),
    );
  }
}

class ToggleRow extends StatelessWidget {
  const ToggleRow({super.key, required this.title, required this.value, required this.onChanged, this.subtitle, this.icon});

  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: RowItem(
      title: title,
      subtitle: subtitle,
      icon: icon,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      chevron: false,
      trailing: Switch(value: value, onChanged: onChanged),
    ),
  );
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.help});

  final String text;
  final String? help;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 2, top: 18, bottom: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: context.tt.labelLarge?.copyWith(fontSize: 14)),
        if (help != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(help!, style: context.tt.bodySmall),
          ),
      ],
    ),
  );
}

class InputField extends StatelessWidget {
  const InputField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.help,
    this.icon,
    this.obscure = false,
    this.keyboard,
    this.maxLines = 1,
    this.minLines,
    this.autofocus = false,
    this.onSubmitted,
    this.onChanged,
    this.action,
    this.suffix,
    this.capitalization = TextCapitalization.sentences,
    this.autofill,
    this.maxLength,
    this.error,
    this.enabled = true,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final String? help;
  final IconData? icon;
  final bool obscure;
  final TextInputType? keyboard;
  final int? maxLines;
  final int? minLines;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final TextInputAction? action;
  final Widget? suffix;
  final TextCapitalization capitalization;
  final Iterable<String>? autofill;
  final int? maxLength;
  final String? error;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (label != null)
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(label!, style: context.tt.labelLarge?.copyWith(fontSize: 14)),
        ),
      TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboard,
        maxLines: obscure ? 1 : maxLines,
        minLines: minLines,
        autofocus: autofocus,
        onSubmitted: onSubmitted,
        onChanged: onChanged,
        textInputAction: action,
        textCapitalization: capitalization,
        autofillHints: autofill,
        maxLength: maxLength,
        enabled: enabled,
        style: context.tt.bodyLarge?.copyWith(fontSize: 15.5),
        decoration: InputDecoration(
          hintText: hint,
          errorText: error,
          counterText: '',
          prefixIcon: icon == null ? null : Icon(icon, size: 20),
          suffixIcon: suffix,
        ),
      ),
      if (help != null && error == null)
        Padding(
          padding: const EdgeInsets.only(left: 2, top: 6),
          child: Text(help!, style: context.tt.bodySmall),
        ),
    ],
  );
}

class PickRow extends StatelessWidget {
  const PickRow({super.key, required this.label, required this.value, this.icon, this.onTap, this.onClear});

  final IconData? icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      label: '$label, $value',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        radius: 14,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.line),
          ),
          child: Row(
            children: [
              if (icon != null) ...[Icon(icon, size: 20, color: c.muted), const SizedBox(width: 12)],
              Expanded(
                child: Text(label, style: context.tt.bodyMedium?.copyWith(color: c.muted)),
              ),
              const SizedBox(width: 10),
              Flexible(
                flex: 2,
                child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end, style: context.tt.titleSmall),
              ),
              if (onClear != null) ...[
                const SizedBox(width: 6),
                Pressable(
                  onTap: onClear,
                  radius: 99,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Icon(Icons.close_rounded, size: 18, color: c.faint),
                  ),
                ),
              ] else ...[
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, size: 20, color: c.faint),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class Segments<T> extends StatelessWidget {
  const Segments({super.key, required this.items, required this.value, required this.onChanged, this.ink});

  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final darkInk = ink == null ? !c.dark : ink != Colors.white;
    final picked = ink == null ? c.accent : (darkInk ? const Color(0xFF151318) : Colors.white);
    final onPicked = ink == null ? Colors.white : (darkInk ? Colors.white : const Color(0xFF151318));
    final rest = ink == null ? c.glass : Colors.white.withValues(alpha: darkInk ? 0.45 : 0.16);
    final restText = (ink ?? c.ink).withValues(alpha: ink == null ? 0.7 : 0.8);
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          for (final (i, (v, label)) in items.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                button: true,
                selected: v == value,
                label: label,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (v == value) return;
                    Haptic.light();
                    onChanged(v);
                  },
                  child: AnimatedContainer(
                    duration: Motion.fast,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: v == value && ink == null ? null : (v == value ? picked : rest),
                      gradient: v == value && ink == null ? c.gradient : null,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: v == value || ink != null ? Colors.transparent : (c.dark ? Colors.white.withValues(alpha: 0.12) : c.edge),
                        width: 1.2,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: context.tt.labelMedium?.copyWith(
                            fontSize: 14,
                            fontWeight: v == value ? FontWeight.w700 : FontWeight.w600,
                            color: v == value ? onPicked : restText,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, this.icon, this.selected = false, this.onTap});

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fg = selected ? c.onButton : c.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        radius: 99,
        child: AnimatedContainer(
          duration: Motion.fast,
          constraints: const BoxConstraints(minHeight: 40),
          padding: EdgeInsets.fromLTRB(icon == null ? 15 : 12, 9, 15, 9),
          decoration: BoxDecoration(
            color: selected ? null : c.glass,
            gradient: selected ? c.gradient : null,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: selected ? Colors.transparent : (c.dark ? Colors.white.withValues(alpha: 0.12) : c.edge)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 17, color: selected ? fg : c.accent), const SizedBox(width: 6)],
              Text(
                label,
                style: context.tt.labelMedium?.copyWith(color: fg, fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChoicePills extends StatelessWidget {
  const ChoicePills({super.key, required this.choices, required this.value, required this.onChanged, this.wrap = true});

  final List<Choice> choices;
  final String? value;
  final ValueChanged<String> onChanged;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final pills = [for (final ch in choices) Pill(label: ch.label, icon: ch.icon, selected: ch.id == value, onTap: () => onChanged(ch.id))];
    if (wrap) return Wrap(spacing: 8, runSpacing: 8, children: pills);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: pills.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => pills[i],
      ),
    );
  }
}

class TagLabel extends StatelessWidget {
  const TagLabel(this.text, {super.key, this.color, this.icon});

  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tone = color ?? c.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: c.tintOf(tone), borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: tone), const SizedBox(width: 4)],
          Text(text, style: context.tt.labelSmall?.copyWith(color: tone)),
        ],
      ),
    );
  }
}

class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.value, this.color, this.stripe, this.height = 12});

  final double value;
  final Color? color;
  final Color? stripe;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final lines = stripe ?? c.ink.withValues(alpha: c.dark ? 0.16 : 0.1);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: lines, width: 1.2),
                  borderRadius: BorderRadius.circular(height),
                ),
                child: CustomPaint(
                  painter: Stripes(color: lines, gap: height < 10 ? 5 : 7, width: height < 10 ? 1.6 : 2.4),
                ),
              ),
            ),
            AnimatedFractionallySizedBox(
              duration: Motion.medium,
              curve: Motion.curve,
              widthFactor: value.clamp(0.0, 1.0),
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(color: color, gradient: color == null ? c.gradient : null, borderRadius: BorderRadius.circular(height)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action, this.onAction});

  final IconData icon;
  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
    child: Column(
      children: [
        IconSquare(icon, size: 56),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: context.tt.titleMedium),
        if (message != null) ...[
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Text(
              message!,
              textAlign: TextAlign.center,
              style: context.tt.bodyMedium?.copyWith(color: context.c.muted),
            ),
          ),
        ],
        if (action != null) ...[const SizedBox(height: 18), PrimaryButton(label: action!, onPressed: onAction, expand: false, icon: Icons.add_rounded)],
      ],
    ),
  );
}

class Callout extends StatelessWidget {
  const Callout({super.key, required this.icon, required this.title, this.body, this.color, this.onClose, this.onTap});

  final IconData icon;
  final String title;
  final String? body;
  final Color? color;
  final VoidCallback? onClose;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tone = color ?? c.accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        color: c.tintOf(tone),
        borderColor: tone.withValues(alpha: 0.22),
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        radius: 16,
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, color: tone, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: context.tt.titleSmall),
                  if (body != null && body!.isNotEmpty) Text(body!, style: context.tt.bodySmall?.copyWith(color: c.ink.withValues(alpha: 0.7))),
                ],
              ),
            ),
            if (onClose != null)
              RoundButton(icon: Icons.close_rounded, tooltip: 'Dismiss', onTap: onClose, size: 34, plain: true)
            else if (onTap != null)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Icon(Icons.chevron_right_rounded, color: c.faint),
              )
            else
              const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

class Swatch extends StatelessWidget {
  const Swatch(this.color, {super.key, this.size = 18, this.selected = false});

  final int color;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: Motion.fast,
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Color(color),
      shape: BoxShape.circle,
      border: Border.all(color: selected ? context.c.ink : context.c.ink.withValues(alpha: 0.14), width: selected ? 2.5 : 1),
    ),
  );
}

class FormActions extends StatelessWidget {
  const FormActions({super.key, required this.onSave, this.onDelete, this.label = 'Save', this.loading = false});

  final VoidCallback? onSave;
  final VoidCallback? onDelete;
  final String label;
  final bool loading;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: Row(
      children: [
        if (onDelete != null) ...[
          Expanded(
            child: SecondaryButton(label: 'Delete', icon: Icons.delete_outline_rounded, onPressed: onDelete, color: context.c.bad),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          flex: onDelete == null ? 1 : 2,
          child: PrimaryButton(label: label, onPressed: onSave, loading: loading),
        ),
      ],
    ),
  );
}

class AddButton extends StatelessWidget {
  const AddButton({super.key, required this.onTap, this.label = 'Add', this.icon = Icons.add_rounded});

  final VoidCallback onTap;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(99),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: context.c.dark ? 0.4 : 0.14),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: PrimaryButton(label: label, icon: icon, onPressed: onTap, expand: false, height: 50),
  );
}

Future<T?> showSheet<T>(BuildContext context, {required String title, String? subtitle, required WidgetBuilder builder}) {
  final barrier = Colors.black.withValues(alpha: 0.32);
  if (context.wide) {
    return showDialog<T>(
      context: context,
      barrierColor: barrier,
      builder: (c) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 520, maxHeight: MediaQuery.sizeOf(c).height * 0.88),
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
            child: _Sheet(title: title, subtitle: subtitle, dialog: true, child: builder(c)),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: barrier,
    elevation: 0,
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
      child: _Sheet(title: title, subtitle: subtitle, child: builder(c)),
    ),
  );
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.title, required this.child, this.subtitle, this.dialog = false});

  final String title;
  final String? subtitle;
  final Widget child;
  final bool dialog;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Material(
      type: MaterialType.transparency,
      child: Frosted(
        strong: true,
        radius: dialog ? BorderRadius.circular(26) : const BorderRadius.vertical(top: Radius.circular(28)),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!dialog)
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  width: 38,
                  height: 5,
                  decoration: BoxDecoration(color: c.ink.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(99)),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(pagePad, dialog ? 18 : 12, 12, 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: context.tt.titleLarge),
                            if (subtitle != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(subtitle!, style: context.tt.bodySmall),
                              ),
                          ],
                        ),
                      ),
                    ),
                    RoundButton(icon: Icons.close_rounded, tooltip: 'Close', size: 36, plain: true, onTap: () => Navigator.of(context).maybePop()),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(pagePad, 10, pagePad, 22), child: child),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool> confirm(BuildContext context, {required String title, String? message, String action = 'Delete', bool danger = true}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text('Cancel', style: TextStyle(color: c.c.muted)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(action, style: TextStyle(color: danger ? c.c.bad : c.c.accent)),
        ),
      ],
    ),
  );
  return ok == true;
}

void toast(BuildContext context, String message, {String? action, VoidCallback? onAction}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final width = MediaQuery.sizeOf(context).width;
  final side = math.max(16.0, (width - 440) / 2);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        margin: EdgeInsets.fromLTRB(side, 0, side, context.wide ? 28 : 100),
        duration: const Duration(seconds: 3),
        action: action == null ? null : SnackBarAction(label: action, onPressed: onAction ?? () {}),
      ),
    );
}

Future<DateTime?> pickDate(BuildContext context, {DateTime? initial, DateTime? first, DateTime? last}) {
  final now = DateTime.now();
  return showDatePicker(context: context, initialDate: initial ?? now, firstDate: first ?? DateTime(1940), lastDate: last ?? DateTime(now.year + 30));
}

Future<DateTime?> pickDateTime(BuildContext context, {DateTime? initial}) async {
  final base = initial ?? DateTime.now().add(const Duration(hours: 1));
  final date = await pickDate(context, initial: base, first: DateTime(DateTime.now().year - 1));
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

class EventCard extends StatelessWidget {
  const EventCard({
    super.key,
    required this.color,
    required this.icon,
    required this.kind,
    required this.date,
    required this.text,
    this.foot,
    this.footIcon = Icons.schedule_rounded,
    this.onTap,
  });

  final Color color;
  final IconData icon;
  final String kind;
  final String date;
  final String text;
  final String? foot;
  final IconData footIcon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final inner = c.dark ? Colors.white.withValues(alpha: 0.07) : Colors.white.withValues(alpha: 0.62);
    Widget body = Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: pastel(c, color),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.dark ? Colors.white.withValues(alpha: 0.06) : Colors.white.withValues(alpha: 0.75), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: c.ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  kind,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.labelLarge?.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                date,
                style: context.tt.labelMedium?.copyWith(color: c.ink.withValues(alpha: 0.72), fontWeight: FontWeight.w500),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            decoration: BoxDecoration(color: inner, borderRadius: BorderRadius.circular(16)),
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.tt.titleSmall?.copyWith(fontWeight: FontWeight.w500, height: 1.35),
            ),
          ),
          if (foot != null) ...[
            const SizedBox(height: 8),
            Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: c.dark ? Colors.white.withValues(alpha: 0.1) : Colors.white, borderRadius: BorderRadius.circular(99)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(footIcon, size: 15, color: c.ink),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      foot!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.labelMedium?.copyWith(color: c.ink, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
    if (onTap != null) body = Pressable(onTap: onTap, radius: 24, child: body);
    return Semantics(button: onTap != null, label: [kind, text, date, ?foot].join(', '), excludeSemantics: true, child: body);
  }
}

class Timeline extends StatelessWidget {
  const Timeline({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      children: [
        for (var i = 0; i < children.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 16,
                  child: CustomPaint(
                    painter: Rail(color: c.accent, ring: c.dark ? c.bg : Colors.white, first: i == 0, last: i == children.length - 1),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: i == children.length - 1 ? 0 : 10),
                    child: children[i],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label, required this.icon, this.color, this.ink, this.onTap});

  final String value;
  final String label;
  final IconData icon;
  final Color? color;
  final Color? ink;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final outline = color == null;
    final fg = outline ? (ink ?? c.ink) : c.ink;
    Widget body = Container(
      height: 118,
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      decoration: outline
          ? null
          : BoxDecoration(
              color: c.dark ? const Color(0xFF26222F) : Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.dark ? 0.2 : 0.06),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: outline ? fg.withValues(alpha: 0.16) : null,
              gradient: outline ? null : boldGradient(c, color!),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 17, color: outline ? fg : onTone(c, color!)),
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: context.tt.headlineMedium?.copyWith(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -1, height: 1.05, color: fg),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(label, maxLines: 1, style: context.tt.labelMedium?.copyWith(color: fg.withValues(alpha: 0.72))),
          ),
        ],
      ),
    );
    if (outline) body = DashedBox(color: fg.withValues(alpha: 0.5), child: body);
    if (onTap != null) body = Pressable(onTap: onTap, radius: 22, child: body);
    return Semantics(button: onTap != null, label: '$value $label', excludeSemantics: true, child: body);
  }
}
