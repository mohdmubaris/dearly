import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../data/dreams.dart';
import '../data/store.dart';
import '../services/media.dart';
import '../ui/anim.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import '../ui/style.dart';

class BucketView extends StatefulWidget {
  const BucketView({super.key});

  @override
  State<BucketView> createState() => _BucketViewState();
}

class _BucketViewState extends State<BucketView> {
  String? _category;
  bool _asking = false;

  void _offerMemory(String id) {
    if (_asking) return;
    _asking = true;
    Future.delayed(const Duration(milliseconds: 650), () async {
      if (mounted) {
        final item = context.read<Store>().find(id);
        if (item != null && item.done) await _rememberBucket(context, item);
      }
      _asking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final all = store.sorted(Kind.bucket, (a, b) => a.createdAt.compareTo(b.createdAt));
    final done = all.where((b) => b.done).length;
    final shown = all.where((b) => _category == null || b.category == _category).toList();
    final todo = shown.where((b) => !b.done).toList();
    final finished = shown.where((b) => b.done).toList()..sort((a, b) => (b.t('doneAt') ?? b.updatedAt).compareTo(a.t('doneAt') ?? a.updatedAt));
    void add() => editBucket(context, category: _category);

    if (all.isEmpty) {
      return _Scroll(
        children: [
          EmptyState(
            icon: Icons.flag_outlined,
            title: 'Start your bucket list',
            message: store.solo
                ? 'Big trips, small dates, things to learn. Write down what you want to do together.'
                : 'Big trips, small dates, things to learn. Write down what you want to do together. ${store.partnerFirst} can add to it too.',
            action: 'Add a plan',
            onAction: add,
          ),
        ],
      );
    }

    final left = all.length - done;
    final category = _category == null ? null : choiceOf(bucketCategories, _category!);
    return _Scroll(
      fab: shown.isEmpty ? null : AddButton(label: 'Add a plan', onTap: add),
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('$done of ${all.length} done', style: context.tt.titleMedium)),
                  Text('${(done / all.length * 100).round()}%', style: context.tt.labelMedium?.copyWith(color: c.muted)),
                ],
              ),
              const SizedBox(height: 10),
              ProgressBar(value: done / all.length, height: 14),
              const SizedBox(height: 10),
              Text(left == 0 ? 'Everything is done. Time to dream up more.' : '$left still to do', style: context.tt.bodyMedium),
              const SizedBox(height: 2),
              Text(
                store.solo ? 'Only you can see this list.' : 'Shared with ${store.partnerFirst}. Either of you can tick things off.',
                style: context.tt.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Pill(label: 'All', selected: _category == null, onTap: () => setState(() => _category = null)),
              for (final ch in bucketCategories)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Pill(
                    label: ch.label,
                    icon: ch.icon,
                    selected: _category == ch.id,
                    onTap: () => setState(() => _category = _category == ch.id ? null : ch.id),
                  ),
                ),
            ],
          ),
        ),
        if (shown.isEmpty && category != null)
          EmptyState(
            icon: category.icon,
            title: 'Nothing under ${category.label} yet',
            message: 'Add a plan and pick ${category.label} as its category.',
            action: 'Add a plan',
            onAction: add,
          ),
        if (todo.isNotEmpty)
          Section(
            title: 'To do',
            subtitle: 'Tap the circle when it is done',
            top: 20,
            child: RowGroup(
              indent: 72,
              children: [for (final b in todo) _BucketRow(key: ValueKey(b.id), item: b, onDone: _offerMemory)],
            ),
          ),
        if (finished.isNotEmpty)
          Section(
            title: 'Done',
            top: todo.isEmpty ? 20 : 26,
            child: RowGroup(
              indent: 72,
              children: [for (final b in finished) _BucketRow(key: ValueKey(b.id), item: b, onDone: _offerMemory)],
            ),
          ),
      ],
    );
  }
}

class _Scroll extends StatelessWidget {
  const _Scroll({required this.children, this.fab});

  final List<Widget> children;
  final Widget? fab;

  @override
  Widget build(BuildContext context) {
    final gap = navGap(context);
    return Stack(
      children: [
        Positioned.fill(
          child: ListView(padding: EdgeInsets.fromLTRB(pagePad, 2, pagePad, gap + (fab == null ? 0 : 64)), children: children),
        ),
        if (fab != null) Positioned(right: pagePad, bottom: gap - 8, child: fab!),
      ],
    );
  }
}

class _BucketRow extends StatelessWidget {
  const _BucketRow({super.key, required this.item, required this.onDone});

  final Item item;
  final ValueChanged<String> onDone;

  @override
  Widget build(BuildContext context) {
    final category = choiceOf(bucketCategories, item.category);
    final target = item.t('target');
    final doneAt = item.t('doneAt');
    final note = item.s('note');
    final line = item.done ? item.s('doneNote') : '';
    final photo = item.done ? item.s('donePhoto') : '';
    final details = [
      category.label,
      if (item.done && doneAt != null) 'Done on ${longDate(doneAt)}' else if (!item.done && target != null) 'By ${longDate(target)}',
      if (line.isNotEmpty) line else if (note.isNotEmpty) note,
    ];
    return RowItem(
      leading: _Check(item: item, onDone: onDone),
      title: item.title,
      subtitle: details.join(' · '),
      trailing: photo.isEmpty ? null : ExcludeSemantics(child: SizedBox(width: 48, height: 48, child: Photo(photo, radius: 14))),
      onTap: () => editBucket(context, item: item),
    );
  }
}

class _Check extends StatefulWidget {
  const _Check({required this.item, required this.onDone});

  final Item item;
  final ValueChanged<String> onDone;

  @override
  State<_Check> createState() => _CheckState();
}

class _CheckState extends State<_Check> {
  bool _ticking = false;

  void _tap() {
    if (_ticking) return;
    final store = context.read<Store>();
    final item = widget.item;
    if (item.done) {
      store.update(item, {'done': false, 'doneAt': null});
      return;
    }
    final onDone = widget.onDone;
    setState(() => _ticking = true);
    celebrateDream(context, origin: Celebrate.centerOf(context));
    Future.delayed(Duration(milliseconds: Motion.off(context) ? 0 : 380), () {
      store.update(item, {'done': true, 'doneAt': DateTime.now().toIso8601String()});
      onDone(item.id);
      if (mounted) setState(() => _ticking = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final done = widget.item.done || _ticking;
    return Semantics(
      button: true,
      checked: widget.item.done,
      label: widget.item.done ? 'Mark ${widget.item.title} as not done' : 'Mark ${widget.item.title} as done',
      excludeSemantics: true,
      onTap: _tap,
      child: Pressable(
        radius: 99,
        haptic: false,
        onTap: _tap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: AnimatedScale(
              scale: _ticking ? 1.18 : 1,
              duration: Motion.fast,
              curve: Curves.easeOutBack,
              child: AnimatedContainer(
                duration: Motion.fast,
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? c.accent : Colors.transparent,
                  border: Border.all(color: c.accent, width: 2),
                ),
                child: done ? Icon(Icons.check_rounded, size: 18, color: c.onAccent) : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

void celebrateDream(BuildContext context, {Offset? origin}) {
  Haptic.success();
  final at = origin ?? Celebrate.centerOf(context);
  Celebrate.hearts(context, origin: at, count: 16);
  Confetti.burst(context, origin: at);
}

class Confetti {
  static void burst(BuildContext context, {Offset? origin, int count = 46}) {
    if (Motion.off(context)) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final size = MediaQuery.sizeOf(context);
    final start = origin ?? Offset(size.width / 2, size.height * 0.55);
    final c = context.c;
    final colors = [c.accent, c.glow, c.secondary, Bold.yellow, Bold.blue, Bold.green, Bold.purple, Colors.white];
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: _ConfettiBurst(origin: start, count: count, colors: colors, onDone: () => entry.remove()),
      ),
    );
    overlay.insert(entry);
  }
}

class _ConfettiBurst extends StatefulWidget {
  const _ConfettiBurst({required this.origin, required this.count, required this.colors, required this.onDone});

  final Offset origin;
  final int count;
  final List<Color> colors;
  final VoidCallback onDone;

  @override
  State<_ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<_ConfettiBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  late final List<_Bit> _bits;

  @override
  void initState() {
    super.initState();
    final r = math.Random();
    _bits = List.generate(widget.count, (i) {
      final angle = -math.pi / 2 + (r.nextDouble() - 0.5) * 2.3;
      final speed = 420 + r.nextDouble() * 560;
      return _Bit(
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        spin: (r.nextDouble() - 0.5) * 16,
        wobble: r.nextDouble() * math.pi * 2,
        width: 6 + r.nextDouble() * 5,
        height: 9 + r.nextDouble() * 7,
        round: r.nextDouble() < 0.3,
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
  Widget build(BuildContext context) => SizedBox.expand(child: CustomPaint(painter: _ConfettiPainter(_c, _bits, widget.origin)));
}

class _Bit {
  const _Bit({
    required this.vx,
    required this.vy,
    required this.spin,
    required this.wobble,
    required this.width,
    required this.height,
    required this.round,
    required this.color,
  });

  final double vx;
  final double vy;
  final double spin;
  final double wobble;
  final double width;
  final double height;
  final bool round;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.anim, this.bits, this.origin) : super(repaint: anim);

  final Animation<double> anim;
  final List<_Bit> bits;
  final Offset origin;

  static const _drag = 1.7;
  static const _gravity = 760.0;

  @override
  void paint(Canvas canvas, Size size) {
    final v = anim.value;
    final t = v * 1.8;
    final fade = v < 0.65 ? 1.0 : (1 - (v - 0.65) / 0.35).clamp(0.0, 1.0);
    final slow = (1 - math.exp(-_drag * t)) / _drag;
    final paint = Paint();
    for (final b in bits) {
      final x = origin.dx + b.vx * slow + math.sin(b.wobble + t * 7) * 10 * t;
      final y = origin.dy + b.vy * slow + 0.5 * _gravity * t * t * 0.55;
      paint.color = b.color.withValues(alpha: b.color.a * fade);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(b.spin * t);
      if (b.round) {
        canvas.drawCircle(Offset.zero, b.width / 2, paint);
      } else {
        final flip = math.cos(t * b.spin * 0.8).abs().clamp(0.2, 1.0);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: b.width, height: b.height * flip), const Radius.circular(2)),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.bits != bits || old.origin != origin;
}

Future<void> _rememberBucket(BuildContext context, Item item) => showSheet<void>(
  context,
  title: 'Ticked off',
  subtitle: 'Want to keep a memory of it?',
  builder: (_) => _RememberForm(item: item),
);

class _RememberForm extends StatefulWidget {
  const _RememberForm({required this.item});

  final Item item;

  @override
  State<_RememberForm> createState() => _RememberFormState();
}

class _RememberFormState extends State<_RememberForm> {
  final _line = TextEditingController();
  String? _photo;
  bool _picking = false;

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  Future<void> _pick({bool camera = false}) async {
    setState(() => _picking = true);
    final ids = await context.read<Media>().pick(single: true, camera: camera);
    if (!mounted) return;
    setState(() {
      _picking = false;
      if (ids.isNotEmpty) _photo = ids.first;
    });
  }

  void _save() {
    final store = context.read<Store>();
    final memory = store.rememberBucket(widget.item, line: _line.text, photo: _photo);
    Haptic.success();
    Navigator.of(context).pop();
    if (memory != null) toast(context, 'Saved to your memories');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final media = context.read<Media>();
    final category = choiceOf(bucketCategories, widget.item.category);
    final photo = _photo;
    final ready = photo != null || _line.text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            IconSquare(category.icon, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium),
                  Text('Done on ${longDate(DateTime.now())}', style: context.tt.bodySmall),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SizedBox(
          height: 180,
          child: AnimatedSwitcher(
            duration: Motion.medium,
            child: photo == null
                ? PhotoPickBox(
                    key: const ValueKey('pick'),
                    busy: _picking,
                    onPick: _picking ? null : _pick,
                    onCamera: media.hasCamera && !_picking ? () => _pick(camera: true) : null,
                  )
                : Stack(
                    key: ValueKey(photo),
                    fit: StackFit.expand,
                    children: [
                      Photo(photo, radius: 20),
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Tooltip(
                          message: 'Remove photo',
                          child: Semantics(
                            button: true,
                            label: 'Remove photo',
                            excludeSemantics: true,
                            child: Pressable(
                              radius: 99,
                              onTap: () => setState(() => _photo = null),
                              child: SizedBox(
                                width: 40,
                                height: 40,
                                child: Center(
                                  child: Container(
                                    width: 28,
                                    height: 28,
                                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), shape: BoxShape.circle),
                                    child: const Icon(Icons.close_rounded, size: 17, color: Colors.white),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 18),
        InputField(
          controller: _line,
          label: 'A line about it',
          hint: 'How did it feel?',
          icon: Icons.edit_note_rounded,
          maxLines: 3,
          minLines: 1,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Text(
          photo == null ? 'Add a photo and it goes on your timeline too.' : 'This also goes on your timeline as a memory.',
          style: context.tt.bodySmall?.copyWith(color: photo == null ? c.muted : c.accent),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: SecondaryButton(label: 'Not now', onPressed: () => Navigator.of(context).pop()),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: PrimaryButton(label: photo == null ? 'Save' : 'Save memory', icon: Icons.favorite_rounded, onPressed: ready ? _save : null),
            ),
          ],
        ),
      ],
    );
  }
}

class PhotoPickBox extends StatelessWidget {
  const PhotoPickBox({super.key, required this.busy, this.onPick, this.onCamera, this.label = 'Add a photo', this.hint = 'Optional'});

  final bool busy;
  final VoidCallback? onPick;
  final VoidCallback? onCamera;
  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: onCamera == null,
      onTap: onPick,
      child: Pressable(
        onTap: onPick,
        radius: 20,
        child: DashedBox(
          radius: 20,
          color: c.accent.withValues(alpha: 0.5),
          child: Container(
            decoration: BoxDecoration(gradient: c.wash, borderRadius: BorderRadius.circular(20)),
            child: busy
                ? Center(child: Loader(color: c.accent))
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_photo_alternate_outlined, size: 32, color: c.accent),
                      const SizedBox(height: 8),
                      Text(label, style: context.tt.titleSmall?.copyWith(color: c.accent)),
                      const SizedBox(height: 2),
                      Text(hint, style: context.tt.bodySmall),
                      if (onCamera != null) ...[
                        const SizedBox(height: 8),
                        QuietButton(label: 'Use the camera', icon: Icons.photo_camera_outlined, onPressed: onCamera),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

Future<void> editBucket(BuildContext context, {Item? item, String? category, String? title}) {
  final store = context.read<Store>();
  return showSheet<void>(
    context,
    title: item == null ? 'Add a plan' : 'Edit plan',
    subtitle: store.solo ? 'Only you can see this.' : 'Shared with ${store.partnerFirst}.',
    builder: (_) => _BucketForm(item: item, category: category, title: title),
  );
}

class _BucketForm extends StatefulWidget {
  const _BucketForm({this.item, this.category, this.title});

  final Item? item;
  final String? category;
  final String? title;

  @override
  State<_BucketForm> createState() => _BucketFormState();
}

class _BucketFormState extends State<_BucketForm> {
  late final _title = TextEditingController(text: widget.item?.title ?? widget.title ?? '');
  late final _note = TextEditingController(text: widget.item?.s('note') ?? '');
  late String _category = widget.item?.category ?? widget.category ?? 'travel';
  late DateTime? _target = widget.item?.t('target');

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      toast(context, 'What do you want to do together?');
      return;
    }
    final store = context.read<Store>();
    final data = <String, dynamic>{
      'title': title,
      'category': _category,
      'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      'target': _target == null ? null : isoDay(_target!),
    };
    if (widget.item == null) {
      store.add(Kind.bucket, data..removeWhere((_, v) => v == null));
    } else {
      store.update(widget.item!, data);
    }
    Haptic.success();
    Navigator.of(context).pop();
  }

  Future<void> _pickTarget() async {
    final now = DateTime.now();
    final target = _target;
    final first = target != null && target.isBefore(now) ? target : now;
    final picked = await pickDate(context, initial: target, first: first);
    if (picked != null && mounted) setState(() => _target = picked);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final item = widget.item;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InputField(
          controller: _title,
          label: 'What do you want to do?',
          hint: 'See the northern lights',
          icon: Icons.flag_outlined,
          autofocus: item == null && widget.title == null,
        ),
        const FieldLabel('Category'),
        ChoicePills(choices: bucketCategories, value: _category, onChanged: (v) => setState(() => _category = v)),
        const FieldLabel('Do it by', help: 'Leave it as Someday if there is no date yet.'),
        PickRow(
          icon: Icons.event_outlined,
          label: 'Target date',
          value: _target == null ? 'Someday' : longDate(_target!),
          onClear: _target == null ? null : () => setState(() => _target = null),
          onTap: _pickTarget,
        ),
        const SizedBox(height: 18),
        InputField(controller: _note, label: 'Note', hint: 'Optional', icon: Icons.notes_rounded, maxLines: 3, minLines: 1),
        FormActions(
          label: item == null ? 'Add to the list' : 'Save changes',
          onSave: _save,
          onDelete: item == null
              ? null
              : () {
                  store.remove(item);
                  Navigator.of(context).pop();
                  toast(context, 'Plan deleted', action: 'Undo', onAction: () => store.restore(item));
                },
        ),
      ],
    );
  }
}
