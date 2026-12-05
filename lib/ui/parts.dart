import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../data/store.dart';
import '../services/media.dart';
import 'glass.dart';
import 'motion.dart';
import 'theme.dart';

double bottomGap(BuildContext context) => context.wide ? 36 : 118 + MediaQuery.paddingOf(context).bottom;

Future<T?> open<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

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
            return const SizedBox.expand(child: Shimmer(height: double.infinity, radius: 0));
          }
          return ColoredBox(
            color: context.d.field,
            child: Center(child: Icon(Icons.image_rounded, color: context.d.faint)),
          );
        },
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
    final photo = profile?.s('photo') ?? '';
    Uint8List? bytes;
    if (photo.isNotEmpty) {
      bytes = media.cached(photo);
      if (bytes == null) media.load(photo);
    }
    return Avatar(
      name: me ? store.myName : store.partnerName,
      size: size,
      alt: !me,
      image: bytes == null ? null : MemoryImage(bytes),
    );
  }
}

class TabHeader extends StatelessWidget {
  const TabHeader({super.key, required this.title, this.subtitle, this.actions = const [], this.leading});

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
    child: Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (subtitle != null) Text(subtitle!, style: context.tt.bodySmall?.copyWith(fontSize: 13.5)),
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.headlineMedium),
            ],
          ),
        ),
        for (final a in actions) ...[const SizedBox(width: 8), a],
      ],
    ),
  );
}

class TabPage extends StatelessWidget {
  const TabPage({super.key, required this.header, required this.children, this.fab, this.top, this.maxWidth = 760});

  final Widget header;
  final List<Widget> children;
  final Widget? fab;
  final Widget? top;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Stack(
          children: [
            Column(
              children: [
                header,
                if (top != null) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: top),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(16, 2, 16, bottomGap(context) + (fab == null ? 0 : 56)),
                    children: children,
                  ),
                ),
              ],
            ),
            if (fab != null) Positioned(right: 18, bottom: bottomGap(context) - 14, child: fab!),
          ],
        ),
      ),
    ),
  );
}

class ChoiceRow extends StatelessWidget {
  const ChoiceRow({super.key, required this.choices, required this.value, required this.onChanged, this.wrap = true});

  final List<Choice> choices;
  final String? value;
  final ValueChanged<String> onChanged;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final pills = [
      for (final c in choices)
        Pill(label: c.label, icon: c.icon, selected: c.id == value, onTap: () => onChanged(c.id)),
    ];
    if (wrap) return Wrap(spacing: 8, runSpacing: 8, children: pills);
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: pills.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => pills[i],
      ),
    );
  }
}

class FormLabel extends StatelessWidget {
  const FormLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, top: 16, bottom: 8),
    child: Text(text, style: context.tt.labelMedium?.copyWith(color: context.d.muted)),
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
    padding: const EdgeInsets.only(top: 22),
    child: Row(
      children: [
        if (onDelete != null) ...[
          IconBtn(icon: Icons.delete_outline_rounded, tooltip: 'Delete', onTap: onDelete, size: 54, color: context.d.bad),
          const SizedBox(width: 12),
        ],
        Expanded(child: PrimaryButton(label: label, onPressed: onSave, loading: loading)),
      ],
    ),
  );
}

class Notice extends StatelessWidget {
  const Notice({super.key, required this.icon, required this.title, this.body, this.color, this.onClose, this.onTap});

  final IconData icon;
  final String title;
  final String? body;
  final Color? color;
  final VoidCallback? onClose;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final c = color ?? d.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Glass(
        radius: 20,
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        color: c.withValues(alpha: d.dark ? 0.18 : 0.1),
        borderColor: c.withValues(alpha: 0.28),
        shadow: false,
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, color: c, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: context.tt.titleSmall),
                  if (body != null && body!.isNotEmpty) Text(body!, style: context.tt.bodySmall),
                ],
              ),
            ),
            if (onClose != null)
              IconBtn(icon: Icons.close_rounded, tooltip: 'Dismiss', onTap: onClose, size: 34)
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
      border: Border.all(
        color: selected ? context.d.primary : context.d.ink.withValues(alpha: 0.16),
        width: selected ? 3 : 1,
      ),
    ),
  );
}
