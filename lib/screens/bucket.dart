import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../ui/glass.dart';
import '../ui/motion.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';

class BucketView extends StatefulWidget {
  const BucketView({super.key});

  @override
  State<BucketView> createState() => _BucketViewState();
}

class _BucketViewState extends State<BucketView> {
  String? _category;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final all = store.sorted(Kind.bucket, (a, b) => a.createdAt.compareTo(b.createdAt));
    final done = all.where((b) => b.done).length;
    final shown = all.where((b) => _category == null || b.category == _category).toList()
      ..sort((a, b) => a.done == b.done ? 0 : (a.done ? 1 : -1));

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.fromLTRB(16, 2, 16, bottomGap(context) + 56),
          children: [
            Glass(
              gradient: d.wash,
              child: Row(
                children: [
                  Ring(
                    progress: all.isEmpty ? 0 : done / all.length,
                    size: 76,
                    stroke: 8,
                    child: Text(
                      all.isEmpty ? '0' : '${(done / all.length * 100).round()}%',
                      style: context.tt.titleMedium?.copyWith(fontSize: 17),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('$done of ${all.length} done', style: context.tt.titleLarge),
                        const SizedBox(height: 2),
                        Text(
                          all.isEmpty
                              ? 'Dream up things to do together'
                              : (done == all.length ? 'Everything ticked. Dream bigger.' : '${all.length - done} still to come'),
                          style: context.tt.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Pill(label: 'All', selected: _category == null, onTap: () => setState(() => _category = null)),
                  for (final c in bucketCategories)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Pill(
                        label: c.label,
                        icon: c.icon,
                        selected: _category == c.id,
                        onTap: () => setState(() => _category = _category == c.id ? null : c.id),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (shown.isEmpty)
              EmptyState(
                icon: Icons.flag_rounded,
                title: 'Nothing here yet',
                action: 'Add a plan',
                onAction: () => editBucket(context, category: _category),
              ),
            for (var i = 0; i < shown.length; i++)
              Entrance(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _BucketTile(item: shown[i]),
                ),
              ),
          ],
        ),
        Positioned(
          right: 18,
          bottom: bottomGap(context) - 14,
          child: AddFab(label: 'Add plan', onTap: () => editBucket(context, category: _category)),
        ),
      ],
    );
  }
}

class _BucketTile extends StatelessWidget {
  const _BucketTile({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final store = context.read<Store>();
    final category = choiceOf(bucketCategories, item.category);
    final target = item.t('target');
    return Glass(
      radius: 20,
      padding: const EdgeInsets.all(14),
      onTap: () => editBucket(context, item: item),
      child: Row(
        children: [
          Builder(
            builder: (button) => Tap(
              radius: 99,
              scale: 0.85,
              onTap: () {
                final done = !item.done;
                store.update(item, {'done': done, 'doneAt': done ? DateTime.now().toIso8601String() : null});
                if (done) {
                  Haptic.success();
                  Celebrate.hearts(button, origin: Celebrate.centerOf(button), count: 16);
                }
              },
              child: AnimatedContainer(
                duration: Motion.medium,
                curve: Motion.spring,
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: item.done ? d.gradient : null,
                  border: item.done ? null : Border.all(color: d.primary, width: 2),
                ),
                child: item.done ? const Icon(Icons.check_rounded, color: Colors.white, size: 19) : null,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.titleSmall?.copyWith(
                    fontSize: 15,
                    decoration: item.done ? TextDecoration.lineThrough : null,
                    color: item.done ? d.muted : null,
                  ),
                ),
                if (item.s('note').isNotEmpty || target != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    [if (target != null) 'By ${longDate(target)}', if (item.s('note').isNotEmpty) item.s('note')].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          IconBubble(category.icon, size: 36),
        ],
      ),
    );
  }
}

Future<void> editBucket(BuildContext context, {Item? item, String? category, String? title}) => showSheet<void>(
  context,
  title: item == null ? 'New plan' : 'Edit plan',
  builder: (_) => _BucketForm(item: item, category: category, title: title),
);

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

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final item = widget.item;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppField(
          controller: _title,
          hint: 'See the northern lights',
          icon: Icons.flag_rounded,
          autofocus: item == null && widget.title == null,
        ),
        const SizedBox(height: 14),
        ChoiceRow(choices: bucketCategories, value: _category, onChanged: (v) => setState(() => _category = v)),
        const SizedBox(height: 14),
        PickerTile(
          icon: Icons.event_rounded,
          label: 'Target date',
          value: _target == null ? 'Someday' : longDate(_target!),
          onClear: _target == null ? null : () => setState(() => _target = null),
          onTap: () async {
            final picked = await pickDate(context, initial: _target, first: DateTime.now());
            if (picked != null) setState(() => _target = picked);
          },
        ),
        const SizedBox(height: 10),
        AppField(controller: _note, hint: 'Note (optional)', icon: Icons.notes_rounded, maxLines: 3, minLines: 1),
        FormActions(
          onSave: _save,
          onDelete: item == null
              ? null
              : () {
                  store.remove(item);
                  Navigator.of(context).pop();
                  toast(context, 'Deleted', action: 'Undo', onAction: () => store.restore(item));
                },
        ),
      ],
    );
  }
}
