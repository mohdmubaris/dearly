import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../ui/glass.dart';
import '../ui/motion.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';

class DaysTab extends StatelessWidget {
  const DaysTab({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<Nav>();
    final store = context.watch<Store>();
    final section = nav.sub[Nav.days] ?? 0;
    return TabPage(
      header: const TabHeader(title: 'Days', subtitle: 'Countdowns and reminders'),
      top: Segmented<int>(
        options: const [(0, 'Special days'), (1, 'Reminders')],
        value: section,
        onChanged: (v) => nav.setSection(Nav.days, v),
      ),
      fab: AddFab(
        label: section == 0 ? 'Add day' : 'Add reminder',
        onTap: () => section == 0 ? editDay(context) : editReminder(context),
      ),
      children: section == 0 ? _days(context, store) : _reminders(context, store),
    );
  }

  List<Widget> _days(BuildContext context, Store store) {
    final d = context.d;
    final upcoming = store.upcomingDays();
    final past = store.pastDays();
    return [
      if (upcoming.isEmpty && past.isEmpty)
        EmptyState(
          icon: Icons.event_rounded,
          title: 'Birthdays, anniversaries and firsts live here',
          action: 'Add a day',
          onAction: () => editDay(context),
        ),
      for (var i = 0; i < upcoming.length; i++)
        Entrance(
          index: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Glass(
              radius: 22,
              padding: const EdgeInsets.all(14),
              gradient: i == 0 ? d.wash : null,
              onTap: upcoming[i].item == null ? null : () => editDay(context, item: upcoming[i].item),
              child: Row(
                children: [
                  Ring(
                    progress: 1 - (upcoming[i].daysLeft / 365).clamp(0.0, 1.0),
                    size: 62,
                    stroke: 6,
                    child: upcoming[i].daysLeft == 0
                        ? Beat(child: Icon(Icons.celebration_rounded, color: d.primary, size: 24))
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                upcoming[i].daysLeft > 999 ? '999+' : '${upcoming[i].daysLeft}',
                                style: context.tt.titleMedium?.copyWith(height: 1, fontSize: 17),
                              ),
                              Text('days', style: context.tt.bodySmall?.copyWith(fontSize: 10)),
                            ],
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(upcoming[i].title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium),
                        const SizedBox(height: 3),
                        Text(
                          '${weekday(upcoming[i].date)}, ${longDate(upcoming[i].date)}',
                          style: context.tt.bodySmall,
                        ),
                        if (upcoming[i].milestone)
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Tag('Milestone', icon: Icons.auto_awesome_rounded),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconBubble(
                    upcoming[i].milestone ? Icons.favorite_rounded : choiceOf(dayTypes, upcoming[i].type).icon,
                    size: 38,
                  ),
                ],
              ),
            ),
          ),
        ),
      if (past.isNotEmpty) ...[
        const SectionTitle('Looking back'),
        for (final day in past)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Tile(
              title: day.title,
              subtitle: '${longDate(day.date!)} · ${inDays(daysBetween(DateTime.now(), day.date!))}',
              leading: IconBubble(choiceOf(dayTypes, day.type).icon, size: 40),
              onTap: () => editDay(context, item: day),
            ),
          ),
      ],
    ];
  }

  List<Widget> _reminders(BuildContext context, Store store) {
    final d = context.d;
    final active = store.reminders();
    final done = store.reminders(done: true).take(12).toList();
    final now = DateTime.now();
    return [
      if (active.isEmpty && done.isEmpty)
        EmptyState(
          icon: Icons.notifications_active_rounded,
          title: 'Never forget the small things',
          action: 'Add a reminder',
          onAction: () => editReminder(context),
        ),
      for (var i = 0; i < active.length; i++)
        Entrance(
          index: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ReminderTile(item: active[i], overdue: active[i].date != null && active[i].date!.isBefore(now)),
          ),
        ),
      if (done.isNotEmpty) ...[
        const SectionTitle('Done'),
        for (final r in done)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Tile(
              title: r.title,
              strike: true,
              leading: Tap(
                radius: 99,
                onTap: () => store.completeReminder(r),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: d.primary),
                  child: const Icon(Icons.check_rounded, color: Colors.white, size: 18),
                ),
              ),
              onTap: () => editReminder(context, item: r),
            ),
          ),
      ],
    ];
  }
}

class _ReminderTile extends StatelessWidget {
  const _ReminderTile({required this.item, required this.overdue});

  final Item item;
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final store = context.read<Store>();
    final repeat = item.s('repeat', 'none');
    return Glass(
      radius: 20,
      padding: const EdgeInsets.all(14),
      onTap: () => editReminder(context, item: item),
      child: Row(
        children: [
          Builder(
            builder: (button) => Tap(
              radius: 99,
              scale: 0.85,
              onTap: () {
                Celebrate.hearts(button, origin: Celebrate.centerOf(button), count: 8);
                Haptic.success();
                store.completeReminder(item);
              },
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: overdue ? d.warn : d.primary, width: 2),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall?.copyWith(fontSize: 15)),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (item.date != null)
                      Tag(dateTimeLabel(item.date!), color: overdue ? d.warn : d.muted, icon: Icons.schedule_rounded),
                    if (repeat != 'none') Tag(choiceOf(repeats, repeat).label, icon: Icons.repeat_rounded),
                    if (item.isPrivate) Tag('Only me', color: d.muted, icon: Icons.lock_rounded),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> editDay(BuildContext context, {Item? item, String? type}) => showSheet<void>(
  context,
  title: item == null ? 'New special day' : 'Edit day',
  builder: (_) => _DayForm(item: item, type: type),
);

class _DayForm extends StatefulWidget {
  const _DayForm({this.item, this.type});

  final Item? item;
  final String? type;

  @override
  State<_DayForm> createState() => _DayFormState();
}

class _DayFormState extends State<_DayForm> {
  late final _title = TextEditingController(text: widget.item?.title ?? '');
  late final _note = TextEditingController(text: widget.item?.s('note') ?? '');
  late String _type = widget.item?.type ?? widget.type ?? 'anniversary';
  late DateTime? _date = widget.item?.date;
  late bool _yearly = widget.item?.b('yearly', true) ?? (_type != 'reunion' && _type != 'trip');
  late List<int> _remind = widget.item == null || !widget.item!.data.containsKey('remind')
      ? [0, 1, 7]
      : widget.item!.ints('remind');

  static const _offsets = [(0, 'On the day'), (1, '1 day before'), (7, '1 week before'), (30, '1 month before')];

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    final date = _date;
    if (title.isEmpty || date == null) {
      toast(context, title.isEmpty ? 'Give it a name' : 'Choose a date');
      return;
    }
    final store = context.read<Store>();
    final data = <String, dynamic>{
      'title': title,
      'type': _type,
      'date': isoDay(date),
      'yearly': _yearly,
      'remind': _remind,
      'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
    };
    if (widget.item == null) {
      store.add(Kind.day, data..removeWhere((_, v) => v == null));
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
          hint: '${store.partnerFirst}\'s birthday',
          icon: choiceOf(dayTypes, _type).icon,
          autofocus: item == null,
          capitalization: TextCapitalization.sentences,
        ),
        const SizedBox(height: 14),
        ChoiceRow(
          choices: dayTypes,
          value: _type,
          onChanged: (v) => setState(() {
            _type = v;
            if (item == null) _yearly = v != 'reunion' && v != 'trip';
          }),
        ),
        const SizedBox(height: 14),
        PickerTile(
          icon: Icons.event_rounded,
          label: 'Date',
          value: _date == null ? 'Choose' : longDate(_date!),
          onTap: () async {
            final picked = await pickDate(context, initial: _date);
            if (picked != null) setState(() => _date = picked);
          },
        ),
        const SizedBox(height: 10),
        SwitchTile(
          icon: Icons.event_repeat_rounded,
          label: 'Every year',
          value: _yearly,
          onChanged: (v) => setState(() => _yearly = v),
        ),
        const FormLabel('Remind me'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (offset, label) in _offsets)
              Pill(
                label: label,
                selected: _remind.contains(offset),
                onTap: () => setState(() {
                  _remind = _remind.contains(offset)
                      ? _remind.where((o) => o != offset).toList()
                      : ([..._remind, offset]..sort());
                }),
              ),
          ],
        ),
        const SizedBox(height: 14),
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

Future<void> editReminder(BuildContext context, {Item? item, String? title}) => showSheet<void>(
  context,
  title: item == null ? 'New reminder' : 'Edit reminder',
  builder: (_) => _ReminderForm(item: item, title: title),
);

class _ReminderForm extends StatefulWidget {
  const _ReminderForm({this.item, this.title});

  final Item? item;
  final String? title;

  @override
  State<_ReminderForm> createState() => _ReminderFormState();
}

class _ReminderFormState extends State<_ReminderForm> {
  late final _title = TextEditingController(text: widget.item?.title ?? widget.title ?? '');
  late final _note = TextEditingController(text: widget.item?.s('note') ?? '');
  late DateTime _when = widget.item?.date ?? _defaultTime();
  late String _repeat = widget.item?.s('repeat', 'none') ?? 'none';
  late bool _onlyMe = widget.item?.isPrivate ?? false;

  static DateTime _defaultTime() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + 1, 9);
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      toast(context, 'What should we remind you about?');
      return;
    }
    final store = context.read<Store>();
    final data = <String, dynamic>{
      'title': title,
      'date': _when.toIso8601String(),
      'repeat': _repeat,
      'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
    };
    final item = widget.item;
    if (item == null) {
      store.add(Kind.reminder, data..removeWhere((_, v) => v == null), onlyMe: _onlyMe);
    } else {
      store.update(item, {...data, 'done': false}, onlyMe: store.isMine(item) ? _onlyMe : null);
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
          hint: 'Order flowers',
          icon: Icons.notifications_active_rounded,
          autofocus: item == null,
        ),
        const SizedBox(height: 14),
        PickerTile(
          icon: Icons.schedule_rounded,
          label: 'When',
          value: '${longDate(_when)}, ${clock(_when)}',
          onTap: () async {
            final picked = await pickDateTime(context, initial: _when);
            if (picked != null) setState(() => _when = picked);
          },
        ),
        const FormLabel('Repeat'),
        ChoiceRow(choices: repeats, value: _repeat, onChanged: (v) => setState(() => _repeat = v)),
        const SizedBox(height: 14),
        AppField(controller: _note, hint: 'Note (optional)', icon: Icons.notes_rounded, maxLines: 3, minLines: 1),
        if (item == null || store.isMine(item)) ...[
          const SizedBox(height: 12),
          SwitchTile(
            icon: Icons.lock_rounded,
            label: 'Only me',
            subtitle: 'A surprise? Keep it hidden',
            value: _onlyMe,
            onChanged: (v) => setState(() => _onlyMe = v),
          ),
        ],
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
