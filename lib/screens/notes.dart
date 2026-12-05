import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../ui/glass.dart';
import '../ui/motion.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';

class NotesScreen extends StatelessWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final notes = store.sorted(Kind.note);
    return Screen(
      title: 'Love notes',
      floating: AddFab(label: 'Write', icon: Icons.edit_rounded, onTap: () => editNote(context)),
      child: notes.isEmpty
          ? Center(
              child: EmptyState(
                icon: Icons.mail_rounded,
                title: 'Leave ${store.partnerFirst} a few words',
                action: 'Write a note',
                onAction: () => editNote(context),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 110),
              itemCount: notes.length,
              itemBuilder: (context, i) => Entrance(
                index: i,
                child: Padding(padding: const EdgeInsets.only(bottom: 12), child: _NoteCard(item: notes[i])),
              ),
            ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final d = context.d;
    final mine = store.isMine(item);
    final openOn = item.t('openOn');
    final sealed = store.capsuleSealed(item);
    final hidden = sealed && !mine;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: 0.9,
        child: Glass(
          radius: 24,
          gradient: mine ? d.wash : null,
          onTap: mine ? () => editNote(context, item: item) : (hidden ? null : () => _actions(context, store)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  PersonAvatar(me: mine, size: 26),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text('${store.nameOf(item.author)} · ${ago(item.createdAt)}', style: context.tt.bodySmall),
                  ),
                  if (item.b('pinned')) Icon(Icons.push_pin_rounded, size: 16, color: d.primary),
                  if (openOn != null) ...[
                    const SizedBox(width: 6),
                    Icon(sealed ? Icons.lock_clock_rounded : Icons.mark_email_read_rounded, size: 16, color: d.primary),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              if (hidden)
                Row(
                  children: [
                    const Floaty(distance: 3, seconds: 3, child: IconBubble(Icons.mail_lock_rounded, size: 46, solid: true)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Sealed letter', style: context.tt.titleMedium),
                          Text(
                            'Opens ${inDays(daysBetween(DateTime.now(), openOn!)).toLowerCase()} · ${longDate(openOn)}',
                            style: context.tt.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              else ...[
                Text(item.text, style: Fonts.display(size: 24, color: d.ink, height: 1.25)),
                if (sealed)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Tag('Opens ${longDate(openOn!)}', icon: Icons.lock_clock_rounded),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _actions(BuildContext context, Store store) {
    store.update(item, {'pinned': !item.b('pinned')});
    toast(context, item.b('pinned') ? 'Pinned to home' : 'Unpinned');
  }
}

Future<void> editNote(BuildContext context, {Item? item}) => showSheet<void>(
  context,
  title: item == null ? 'Write a note' : 'Edit note',
  builder: (_) => _NoteForm(item: item),
);

class _NoteForm extends StatefulWidget {
  const _NoteForm({this.item});

  final Item? item;

  @override
  State<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends State<_NoteForm> {
  late final _text = TextEditingController(text: widget.item?.text ?? '');
  late bool _pinned = widget.item?.b('pinned') ?? false;
  late DateTime? _openOn = widget.item?.t('openOn');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    final store = context.read<Store>();
    final data = <String, dynamic>{
      'text': text,
      'pinned': _pinned,
      'openOn': _openOn == null ? null : isoDay(_openOn!),
    };
    if (widget.item == null) {
      store.add(Kind.note, data..removeWhere((_, v) => v == null));
      Celebrate.hearts(context, count: 10);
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
          controller: _text,
          hint: 'Dear ${store.partnerFirst}…',
          maxLines: 8,
          minLines: 4,
          autofocus: item == null,
          maxLength: 2000,
        ),
        const SizedBox(height: 12),
        SwitchTile(
          icon: Icons.push_pin_rounded,
          label: 'Pin to home',
          subtitle: 'Shows on Home and the note widget',
          value: _pinned,
          onChanged: (v) => setState(() => _pinned = v),
        ),
        if (context.feature('capsules')) ...[
          const SizedBox(height: 10),
          PickerTile(
            icon: Icons.lock_clock_rounded,
            label: 'Time capsule',
            value: _openOn == null ? 'Opens now' : 'Opens ${longDate(_openOn!)}',
            onClear: _openOn == null ? null : () => setState(() => _openOn = null),
            onTap: () async {
              final now = DateTime.now();
              final picked = await pickDate(
                context,
                initial: _openOn ?? now.add(const Duration(days: 30)),
                first: now.add(const Duration(days: 1)),
              );
              if (picked != null) setState(() => _openOn = picked);
            },
          ),
        ],
        FormActions(
          label: item == null ? 'Send' : 'Save',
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
