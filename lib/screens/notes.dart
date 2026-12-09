import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../ui/anim.dart';
import '../ui/kit.dart';
import '../ui/style.dart';

class NotesScreen extends StatelessWidget {
  const NotesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final capsules = context.feature('capsules');
    final name = store.partnerFirst;
    final notes = store.sorted(Kind.note);
    final shown = [
      for (final n in notes)
        if (!store.capsuleSealed(n)) n,
    ];
    final sealed = [
      for (final n in notes)
        if (store.capsuleSealed(n)) n,
    ]..sort((a, b) => a.t('openOn')!.compareTo(b.t('openOn')!));
    final empty = notes.isEmpty;

    return AppPage(
      title: 'Love notes',
      intro: 'Short notes for each other. Pin one to show it on Home.',
      bottom: empty ? null : PrimaryButton(label: 'Write a note', icon: Icons.edit_outlined, onPressed: () => editNote(context)),
      children: [
        if (empty)
          EmptyState(
            icon: Icons.mail_outline_rounded,
            title: 'Leave $name a few words',
            message: 'A short note is enough. $name sees it in the app, and you can pin it to Home.',
            action: 'Write a note',
            onAction: () => editNote(context),
          ),
        for (final n in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _NoteCard(item: n),
          ),
        if (sealed.isNotEmpty || capsules)
          Section(
            top: shown.isEmpty ? (empty ? 0 : 4) : 14,
            title: 'Letters that open later',
            subtitle: 'Write it now. It stays sealed until the date you pick.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final n in sealed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _NoteCard(item: n),
                  ),
                if (capsules)
                  RowGroup(
                    children: [
                      RowItem(
                        icon: Icons.lock_clock_outlined,
                        title: 'Write a letter for later',
                        subtitle: '$name can open it on the day you choose',
                        onTap: () => _writeLetter(context),
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.item});

  final Item item;

  void _togglePin(BuildContext context, Store store) {
    store.update(item, {'pinned': !item.b('pinned')});
    toast(context, item.b('pinned') ? 'Pinned to Home' : 'Unpinned');
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final c = context.c;
    final mine = store.isMine(item);
    final openOn = item.t('openOn');
    final sealed = store.capsuleSealed(item);
    final hidden = sealed && !mine;
    final pinned = item.b('pinned');
    final name = store.partnerFirst;
    final VoidCallback? tap = mine ? () => editNote(context, item: item) : (hidden ? null : () => _togglePin(context, store));

    final tags = <Widget>[
      if (pinned && !hidden) const TagLabel('Pinned to Home', icon: Icons.push_pin_rounded),
      if (sealed && mine) TagLabel('Opens ${longDate(openOn!)}', icon: Icons.lock_clock_outlined),
      if (openOn != null && !sealed) TagLabel('Letter, opened ${longDate(openOn)}', icon: Icons.mark_email_read_outlined, color: c.muted),
    ];

    return Panel(
      color: mine ? c.soft : null,
      borderColor: mine ? c.accent.withValues(alpha: 0.18) : null,
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 16),
      onTap: tap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PersonAvatar(me: mine, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(mine ? 'You wrote' : 'From ${store.nameOf(item.author)}', style: context.tt.titleSmall),
                    Text(ago(item.createdAt), style: context.tt.bodySmall),
                  ],
                ),
              ),
              if (mine)
                RoundButton(icon: Icons.edit_outlined, tooltip: 'Edit note', plain: true, size: 44, onTap: tap)
              else if (!hidden)
                RoundButton(
                  icon: pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                  tooltip: pinned ? 'Unpin from Home' : 'Pin to Home',
                  plain: true,
                  size: 44,
                  color: pinned ? c.accent : null,
                  onTap: tap,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: hidden
                ? Row(
                    children: [
                      const IconSquare(Icons.mail_lock_outlined, size: 44, solid: true),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Sealed letter', style: context.tt.titleMedium),
                            Text('Opens ${inDays(daysBetween(DateTime.now(), openOn!)).toLowerCase()}, ${longDate(openOn)}', style: context.tt.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  )
                : Text(item.text, style: context.tt.bodyLarge?.copyWith(height: 1.5)),
          ),
          if (tags.isNotEmpty) ...[const SizedBox(height: 12), Wrap(spacing: 6, runSpacing: 6, children: tags)],
          if (sealed && mine) ...[const SizedBox(height: 6), Text('$name sees a sealed letter until then.', style: context.tt.bodySmall)],
        ],
      ),
    );
  }
}

Future<void> editNote(BuildContext context, {Item? item}) => showSheet<void>(
  context,
  title: item == null ? 'Write a note' : 'Edit note',
  subtitle: '${context.read<Store>().partnerFirst} will see it',
  builder: (_) => _NoteForm(item: item),
);

Future<void> _writeLetter(BuildContext context) => showSheet<void>(
  context,
  title: 'Write a letter for later',
  subtitle: 'It stays sealed until the date you pick',
  builder: (_) => const _NoteForm(later: true),
);

class _NoteForm extends StatefulWidget {
  const _NoteForm({this.item, this.later = false});

  final Item? item;
  final bool later;

  @override
  State<_NoteForm> createState() => _NoteFormState();
}

class _NoteFormState extends State<_NoteForm> {
  late final _text = TextEditingController(text: widget.item?.text ?? '');
  late bool _pinned = widget.item?.b('pinned') ?? false;
  late DateTime? _openOn = widget.item?.t('openOn') ?? (widget.later ? DateTime.now().add(const Duration(days: 30)) : null);
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Write something first');
      return;
    }
    final store = context.read<Store>();
    final data = <String, dynamic>{'text': text, 'pinned': _pinned, 'openOn': _openOn == null ? null : isoDay(_openOn!)};
    if (widget.item == null) {
      store.add(Kind.note, data..removeWhere((_, v) => v == null));
      Celebrate.hearts(context, count: 10);
    } else {
      store.update(widget.item!, data);
    }
    Haptic.success();
    Navigator.of(context).pop();
  }

  Future<void> _pickOpenOn() async {
    final now = DateTime.now();
    final picked = await pickDate(context, initial: _openOn ?? now.add(const Duration(days: 30)), first: now.add(const Duration(days: 1)));
    if (picked != null) setState(() => _openOn = picked);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final item = widget.item;
    final name = store.partnerFirst;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InputField(
          controller: _text,
          label: _openOn == null ? 'Your note' : 'Your letter',
          hint: 'Dear $name,',
          maxLines: 8,
          minLines: 4,
          autofocus: item == null,
          maxLength: 2000,
          error: _error,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: 16),
        RowGroup(
          children: [
            ToggleRow(
              icon: Icons.push_pin_outlined,
              title: 'Pin to Home',
              subtitle: 'Shows on Home and the note widget',
              value: _pinned,
              onChanged: (v) => setState(() => _pinned = v),
            ),
          ],
        ),
        if (context.feature('capsules')) ...[
          const FieldLabel('Open later', help: 'Write it now. It stays sealed until the date you pick.'),
          PickRow(
            icon: Icons.lock_clock_outlined,
            label: 'Opens on',
            value: _openOn == null ? 'Right away' : longDate(_openOn!),
            onClear: _openOn == null ? null : () => setState(() => _openOn = null),
            onTap: _pickOpenOn,
          ),
          if (_openOn != null)
            Padding(
              padding: const EdgeInsets.only(left: 2, top: 6),
              child: Text('$name sees a sealed letter until that day.', style: context.tt.bodySmall),
            ),
        ],
        FormActions(
          label: item == null ? (_openOn == null ? 'Send note' : 'Seal letter') : 'Save changes',
          onSave: _save,
          onDelete: item == null
              ? null
              : () {
                  store.remove(item);
                  Navigator.of(context).pop();
                  toast(context, 'Note deleted', action: 'Undo', onAction: () => store.restore(item));
                },
        ),
      ],
    );
  }
}
