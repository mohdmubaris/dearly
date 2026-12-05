import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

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

class AppBackground extends StatelessWidget {
  const AppBackground({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: d.bg),
        RepaintBoundary(
          child: Loop(
            duration: const Duration(seconds: 28),
            builder: (context, t, _) => CustomPaint(painter: _OrbPainter(t, d.primary, d.secondary, d.dark)),
          ),
        ),
        ?child,
      ],
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.t, this.primary, this.secondary, this.dark);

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
            colors: [color.withValues(alpha: alpha), color.withValues(alpha: alpha * 0.45), color.withValues(alpha: 0)],
            stops: const [0, 0.45, 1],
          ).createShader(rect),
      );
    }

    orb(Offset(w * (0.06 + 0.10 * math.sin(a)), h * (0.02 + 0.07 * math.cos(a))), m * 0.56, primary, dark ? 0.34 : 0.30);
    orb(
      Offset(w * (0.98 - 0.10 * math.cos(a + 1)), h * (0.34 + 0.10 * math.sin(a + 1))),
      m * 0.48,
      secondary,
      dark ? 0.20 : 0.30,
    );
    orb(
      Offset(w * (0.38 + 0.12 * math.sin(a + 2.4)), h * (1.03 - 0.08 * math.cos(a + 2.4))),
      m * 0.52,
      Color.lerp(primary, secondary, 0.5)!,
      dark ? 0.22 : 0.24,
    );
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.t != t || old.primary != primary || old.dark != dark;
}

class Tap extends StatefulWidget {
  const Tap({super.key, required this.child, this.onTap, this.onLongPress, this.radius = 16, this.scale = 0.97, this.haptic = true});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double radius;
  final double scale;
  final bool haptic;

  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _down ? widget.scale : 1,
    duration: Motion.fast,
    curve: Curves.easeOut,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(widget.radius),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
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

class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 24,
    this.shape,
    this.blur = false,
    this.strong = false,
    this.onTap,
    this.onLongPress,
    this.color,
    this.gradient,
    this.shadow = true,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final BorderRadius? shape;
  final bool blur;
  final bool strong;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final Gradient? gradient;
  final bool shadow;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final r = shape ?? BorderRadius.circular(radius);
    Widget body = DecoratedBox(
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? (strong ? d.glassStrong : d.glass)) : null,
        gradient: gradient,
        borderRadius: r,
        border: Border.all(color: borderColor ?? d.stroke),
      ),
      child: Padding(padding: padding, child: child),
    );
    if (blur) {
      body = ClipRRect(
        borderRadius: r,
        child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24), child: body),
      );
    }
    if (onTap != null || onLongPress != null) {
      body = Tap(onTap: onTap, onLongPress: onLongPress, radius: radius, child: body);
    }
    if (shadow) {
      body = CustomPaint(painter: _ShadowPainter(r, d.shadowColor), child: body);
    }
    return body;
  }
}

class _ShadowPainter extends CustomPainter {
  _ShadowPainter(this.radius, this.color);

  final BorderRadius radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shape = radius.toRRect(rect);
    canvas.save();
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(rect.inflate(90))
        ..addRRect(shape),
    );
    canvas.drawRRect(
      shape.shift(const Offset(0, 14)).deflate(10),
      Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShadowPainter old) => old.color != color || old.radius != radius;
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = true,
    this.height = 54,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool expand;
  final double height;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return AnimatedOpacity(
      opacity: onPressed == null ? 0.5 : 1,
      duration: Motion.fast,
      child: Tap(
        onTap: loading ? null : onPressed,
        radius: 999,
        child: Container(
          height: height,
          width: expand ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            gradient: d.gradient,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(
                color: d.primary.withValues(alpha: 0.4),
                blurRadius: 22,
                offset: const Offset(0, 10),
                spreadRadius: -8,
              ),
            ],
          ),
          child: Center(
            widthFactor: 1,
            child: loading
                ? const Dots()
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[Icon(icon, color: Colors.white, size: 20), const SizedBox(width: 8)],
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tt.labelLarge?.copyWith(color: Colors.white, fontSize: 15.5),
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

class SoftButton extends StatelessWidget {
  const SoftButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expand = false,
    this.height = 46,
    this.color,
    this.ghost = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;
  final double height;
  final Color? color;
  final bool ghost;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final c = color ?? d.primary;
    final fg = ghost ? d.ink : c;
    return Opacity(
      opacity: onPressed == null ? 0.5 : 1,
      child: Tap(
        onTap: onPressed,
        radius: 999,
        child: Container(
          height: height,
          width: expand ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: ghost ? d.glass : c.withValues(alpha: d.dark ? 0.2 : 0.12),
            borderRadius: BorderRadius.circular(999),
            border: ghost ? Border.all(color: d.stroke) : null,
          ),
          child: Center(
            widthFactor: 1,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[Icon(icon, color: fg, size: 19), const SizedBox(width: 7)],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.labelLarge?.copyWith(color: fg, fontSize: 14.5),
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

class IconBtn extends StatelessWidget {
  const IconBtn({super.key, required this.icon, required this.tooltip, this.onTap, this.size = 44, this.color, this.filled = false});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final double size;
  final Color? color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Tooltip(
      message: tooltip,
      child: Tap(
        onTap: onTap,
        radius: 999,
        scale: 0.9,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? null : d.glass,
            gradient: filled ? d.gradient : null,
            border: filled ? null : Border.all(color: d.stroke),
          ),
          child: Icon(icon, size: size * 0.46, color: filled ? Colors.white : (color ?? d.ink)),
        ),
      ),
    );
  }
}

class IconBubble extends StatelessWidget {
  const IconBubble(this.icon, {super.key, this.size = 44, this.color, this.solid = false});

  final IconData icon;
  final double size;
  final Color? color;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final c = color ?? d.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: solid ? null : c.withValues(alpha: d.dark ? 0.2 : 0.12),
        gradient: solid ? d.gradient : null,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, size: size * 0.5, color: solid ? Colors.white : c),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.leading,
    this.trailing,
    this.height = 38,
  });

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? leading;
  final Widget? trailing;
  final double height;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final fg = selected ? Colors.white : d.ink;
    final body = AnimatedContainer(
      duration: Motion.fast,
      height: height,
      padding: EdgeInsets.symmetric(horizontal: height * 0.37),
      decoration: BoxDecoration(
        color: selected ? null : d.glass,
        gradient: selected ? d.gradient : null,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: selected ? Colors.transparent : d.stroke),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 7)],
          if (icon != null) ...[Icon(icon, size: height * 0.45, color: selected ? Colors.white : d.primary), const SizedBox(width: 6)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tt.labelMedium?.copyWith(color: fg, fontSize: 13.5, fontWeight: FontWeight.w700),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 6), trailing!],
        ],
      ),
    );
    if (onTap == null && onLongPress == null) return body;
    return Tap(onTap: onTap, onLongPress: onLongPress, radius: 999, child: body);
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color, this.icon});

  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final c = color ?? d.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: d.dark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: c), const SizedBox(width: 4)],
          Text(text, style: context.tt.labelSmall?.copyWith(color: c)),
        ],
      ),
    );
  }
}

class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.options, required this.value, required this.onChanged});

  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: d.glass,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: d.stroke),
      ),
      child: Row(
        children: [
          for (final (v, label) in options)
            Expanded(
              child: Tap(
                onTap: () => onChanged(v),
                radius: 999,
                child: AnimatedContainer(
                  duration: Motion.medium,
                  curve: Motion.curve,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: v == value ? d.gradient : null,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: v == value ? Colors.white : d.muted,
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

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction, this.padding = const EdgeInsets.fromLTRB(4, 22, 0, 10)});

  final String title;
  final String? action;
  final VoidCallback? onAction;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      children: [
        Expanded(child: Text(title, style: context.tt.titleMedium)),
        if (action != null)
          Tap(
            onTap: onAction,
            radius: 10,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                action!,
                style: context.tt.labelMedium?.copyWith(color: context.d.primary, fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.action, this.onAction});

  final IconData icon;
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Floaty(child: IconBubble(icon, size: 76)),
        const SizedBox(height: 18),
        Text(title, textAlign: TextAlign.center, style: context.tt.titleMedium?.copyWith(color: context.d.muted)),
        if (action != null) ...[
          const SizedBox(height: 16),
          PrimaryButton(label: action!, onPressed: onAction, expand: false, height: 46, icon: Icons.add_rounded),
        ],
      ],
    ),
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
    final d = context.d;
    final letter = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: alt
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [d.secondary, Color.lerp(d.secondary, d.primary, 0.55)!],
              )
            : d.gradient,
        border: Border.all(color: Colors.white.withValues(alpha: d.dark ? 0.3 : 0.95), width: math.max(1.5, size * 0.045)),
        image: image == null ? null : DecorationImage(image: image!, fit: BoxFit.cover),
      ),
      child: image == null
          ? Text(
              letter,
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.4, height: 1),
            )
          : null,
    );
  }
}

class Tile extends StatelessWidget {
  const Tile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(14),
    this.strike = false,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsets padding;
  final bool strike;

  @override
  Widget build(BuildContext context) => Glass(
    padding: padding,
    radius: 20,
    onTap: onTap,
    onLongPress: onLongPress,
    child: Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 14)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.tt.titleSmall?.copyWith(
                  fontSize: 15,
                  decoration: strike ? TextDecoration.lineThrough : null,
                  color: strike ? context.d.muted : null,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 10), trailing!],
      ],
    ),
  );
}

class AppField extends StatelessWidget {
  const AppField({
    super.key,
    this.controller,
    this.label,
    this.hint,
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
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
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

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (label != null)
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 7),
          child: Text(label!, style: context.tt.labelMedium?.copyWith(color: context.d.muted)),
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
        style: context.tt.bodyLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 15.5),
        decoration: InputDecoration(
          hintText: hint,
          errorText: error,
          counterText: '',
          prefixIcon: icon == null ? null : Icon(icon, size: 20),
          suffixIcon: suffix,
        ),
      ),
    ],
  );
}

class PickerTile extends StatelessWidget {
  const PickerTile({super.key, required this.icon, required this.label, required this.value, this.onTap, this.onClear});

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Tap(
      onTap: onTap,
      radius: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: d.field,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: d.line),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: d.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: context.tt.labelMedium?.copyWith(color: d.muted))),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tt.titleSmall?.copyWith(fontSize: 14.5),
              ),
            ),
            if (onClear != null) ...[
              const SizedBox(width: 6),
              Tap(onTap: onClear, radius: 99, child: Icon(Icons.close_rounded, size: 18, color: d.faint)),
            ] else ...[
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 20, color: d.faint),
            ],
          ],
        ),
      ),
    );
  }
}

class SwitchTile extends StatelessWidget {
  const SwitchTile({super.key, required this.icon, required this.label, required this.value, required this.onChanged, this.subtitle});

  final IconData icon;
  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Tap(
      onTap: () => onChanged(!value),
      radius: 16,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        decoration: BoxDecoration(
          color: d.field,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: d.line),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: d.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: context.tt.titleSmall?.copyWith(fontSize: 14.5)),
                  if (subtitle != null) Text(subtitle!, style: context.tt.bodySmall),
                ],
              ),
            ),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class Screen extends StatelessWidget {
  const Screen({
    super.key,
    this.title,
    required this.child,
    this.actions = const [],
    this.floating,
    this.maxWidth = 720,
    this.header,
  });

  final String? title;
  final Widget child;
  final List<Widget> actions;
  final Widget? floating;
  final double maxWidth;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: context.d.bg,
      floatingActionButton: floating,
      body: AppBackground(
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Row(
                      children: [
                        if (canPop) ...[
                          IconBtn(
                            icon: Icons.arrow_back_rounded,
                            tooltip: 'Back',
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: header ??
                              Text(
                                title ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.tt.headlineSmall,
                              ),
                        ),
                        for (final a in actions) ...[const SizedBox(width: 8), a],
                      ],
                    ),
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AddFab extends StatelessWidget {
  const AddFab({super.key, required this.onTap, this.label = 'Add', this.icon = Icons.add_rounded});

  final VoidCallback onTap;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => PrimaryButton(label: label, icon: icon, onPressed: onTap, expand: false, height: 52);
}

Future<T?> showSheet<T>(BuildContext context, {required String title, required WidgetBuilder builder}) {
  final barrier = Colors.black.withValues(alpha: 0.4);
  if (context.wide) {
    return showDialog<T>(
      context: context,
      barrierColor: barrier,
      builder: (c) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 520, maxHeight: MediaQuery.sizeOf(c).height * 0.88),
          child: Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
            child: _SheetBody(title: title, dialog: true, child: builder(c)),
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
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
      child: _SheetBody(title: title, child: builder(c)),
    ),
  );
}

class _SheetBody extends StatelessWidget {
  const _SheetBody({required this.title, required this.child, this.dialog = false});

  final String title;
  final Widget child;
  final bool dialog;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Material(
      type: MaterialType.transparency,
      child: Glass(
        strong: true,
        blur: true,
        padding: EdgeInsets.zero,
        shadow: false,
        shape: dialog ? BorderRadius.circular(30) : const BorderRadius.vertical(top: Radius.circular(32)),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!dialog)
                Container(
                  margin: const EdgeInsets.only(top: 10),
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(color: d.line, borderRadius: BorderRadius.circular(99)),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(22, dialog ? 20 : 12, 14, 6),
                child: Row(
                  children: [
                    Expanded(child: Text(title, style: context.tt.titleLarge)),
                    IconBtn(
                      icon: Icons.close_rounded,
                      tooltip: 'Close',
                      size: 38,
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  String? message,
  String action = 'Delete',
  bool danger = true,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text('Cancel', style: TextStyle(color: c.d.muted)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(c, true),
          child: Text(action, style: TextStyle(color: danger ? c.d.bad : c.d.primary)),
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
        margin: EdgeInsets.fromLTRB(side, 0, side, context.wide ? 28 : 96),
        duration: const Duration(seconds: 3),
        action: action == null ? null : SnackBarAction(label: action, onPressed: onAction ?? () {}),
      ),
    );
}

Future<DateTime?> pickDate(BuildContext context, {DateTime? initial, DateTime? first, DateTime? last}) {
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial ?? now,
    firstDate: first ?? DateTime(1940),
    lastDate: last ?? DateTime(now.year + 30),
  );
}

Future<DateTime?> pickDateTime(BuildContext context, {DateTime? initial}) async {
  final base = initial ?? DateTime.now().add(const Duration(hours: 1));
  final date = await pickDate(context, initial: base, first: DateTime(DateTime.now().year - 1));
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}
