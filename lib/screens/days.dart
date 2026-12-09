import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../ui/anim.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import 'dreams.dart';

String _cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

String _ordinal(int n) {
  final teen = n % 100 >= 11 && n % 100 <= 13;
  final suffix = teen
      ? 'th'
      : switch (n % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  return '$n$suffix';
}

String _schedule(String repeat, DateTime d) => switch (repeat) {
  'daily' => 'Every day, ${clock(d)}',
  'weekly' => 'Every week, ${weekday(d)} ${clock(d)}',
  'monthly' => 'Every month on the ${_ordinal(d.day)}, ${clock(d)}',
  'yearly' => 'Every year on ${shortDate(d)}, ${clock(d)}',
  _ => dateTimeLabel(d),
};

String _dayLine(Upcoming u) {
  final yearly = u.item?.b('yearly', true) ?? false;
  return '${weekday(u.date)}, ${longDate(u.date)}${yearly ? ' · Every year' : ''}';
}

class DaysTab extends StatelessWidget {
  const DaysTab({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<Nav>();
    final store = context.watch<Store>();
    final section = nav.sub[Nav.days] ?? 0;
    final empty = section == 0 ? store.upcomingDays().isEmpty && store.pastDays().isEmpty : store.reminders().isEmpty && store.reminders(done: true).isEmpty;
    return TabScreen(
      title: 'Calendar',
      subtitle: 'Special days and reminders, so nothing is forgotten.',
      top: Segments<int>(items: const [(0, 'Special days'), (1, 'Reminders')], value: section == 0 ? 0 : 1, onChanged: (v) => nav.setSection(Nav.days, v)),
      fab: empty
          ? null
          : AddButton(label: section == 0 ? 'Add a special day' : 'Add a reminder', onTap: () => section == 0 ? editDay(context) : editReminder(context)),
      children: section == 0 ? _days(context, store) : _reminders(context, store),
    );
  }

  List<Widget> _days(BuildContext context, Store store) {
    final upcoming = store.upcomingDays();
    final past = store.pastDays();
    if (upcoming.isEmpty && past.isEmpty) {
      return [
        EmptyState(
          icon: Icons.event_outlined,
          title: 'Add your first special day',
          message: 'Birthdays, anniversaries and firsts. We count down and remind you before each one.',
          action: 'Add a special day',
          onAction: () => editDay(context),
        ),
      ];
    }
    final later = upcoming.skip(1).toList();
    final milestones = later.any((u) => u.milestone);
    return [
      if (upcoming.isNotEmpty)
        FadeIn(child: _NextDay(day: upcoming.first))
      else
        Panel(
          padding: EdgeInsets.zero,
          child: RowItem(
            icon: Icons.cake_outlined,
            title: 'Nothing coming up',
            subtitle: 'Add a birthday or anniversary and we count down to it.',
            onTap: () => editDay(context),
          ),
        ),
      if (later.isNotEmpty)
        Section(
          title: 'Coming up',
          subtitle: milestones ? 'Tap a day to change it. Milestones are counted for you.' : 'Tap a day to change it',
          child: RowGroup(
            indent: 80,
            children: [
              for (final u in later)
                RowItem(
                  leading: _Countdown(days: u.daysLeft),
                  title: u.title,
                  subtitle: _dayLine(u),
                  trailing: u.milestone ? const TagLabel('Milestone') : null,
                  onTap: u.item == null ? null : () => editDay(context, item: u.item),
                ),
            ],
          ),
        ),
      const Padding(padding: EdgeInsets.only(top: 26), child: DreamsCard()),
      if (past.isNotEmpty)
        Section(
          title: 'Looking back',
          subtitle: 'One-time days that have passed',
          child: RowGroup(
            children: [
              for (final day in past)
                RowItem(
                  icon: choiceOf(dayTypes, day.type).icon,
                  title: day.title,
                  subtitle: '${longDate(day.date!)} · ${_cap(inDays(daysBetween(DateTime.now(), day.date!)))}',
                  onTap: () => editDay(context, item: day),
                ),
            ],
          ),
        ),
    ];
  }

  List<Widget> _reminders(BuildContext context, Store store) {
    final active = store.reminders();
    final done = store.reminders(done: true).take(12).toList();
    final now = DateTime.now();
    if (active.isEmpty && done.isEmpty) {
      return [
        EmptyState(
          icon: Icons.notifications_none_rounded,
          title: 'Never forget the small things',
          message: 'Flowers to order, a call to make, a gift to wrap. We remind you at the time you pick.',
          action: 'Add a reminder',
          onAction: () => editReminder(context),
        ),
      ];
    }
    return [
      Section(
        top: 0,
        title: 'To do',
        subtitle: active.isEmpty ? null : 'Tap the circle when it is done',
        child: active.isEmpty
            ? Panel(
                padding: EdgeInsets.zero,
                child: RowItem(
                  icon: Icons.done_all_rounded,
                  iconColor: context.c.ok,
                  title: 'All done',
                  subtitle: 'Nothing waiting. Add a reminder when you need one.',
                ),
              )
            : RowGroup(
                indent: 62,
                children: [for (final r in active) _ReminderRow(item: r, overdue: r.date != null && r.date!.isBefore(now))],
              ),
      ),
      if (done.isNotEmpty)
        Section(
          title: 'Done',
          subtitle: 'Tap the tick to bring one back',
          child: RowGroup(indent: 62, children: [for (final r in done) _DoneRow(item: r)]),
        ),
    ];
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.days, this.size = 52});

  final int days;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final big = size > 56;
    return Semantics(
      label: days == 0 ? 'Today' : '$days ${days == 1 ? 'day' : 'days'} left',
      excludeSemantics: true,
      child: Ring(
        progress: 1 - (days / 365).clamp(0.0, 1.0),
        size: size,
        stroke: big ? 6 : 4,
        child: days == 0
            ? Icon(Icons.celebration_rounded, color: c.accent, size: big ? 26 : 20)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(days > 999 ? '999+' : '$days', style: (big ? context.tt.titleLarge : context.tt.titleSmall)?.copyWith(height: 1)),
                  Text(days == 1 ? 'day' : 'days', style: context.tt.bodySmall?.copyWith(fontSize: big ? 11 : 10, height: 1.2)),
                ],
              ),
      ),
    );
  }
}

class _NextDay extends StatelessWidget {
  const _NextDay({required this.day});

  final Upcoming day;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final left = day.daysLeft;
    final item = day.item;
    return Panel(
      onTap: item == null ? null : () => editDay(context, item: item),
      child: Row(
        children: [
          _Countdown(days: left, size: 66),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  left == 0 ? 'Today' : 'Next up, ${inDays(left).toLowerCase()}',
                  style: context.tt.labelMedium?.copyWith(color: c.accent, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(day.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium),
                const SizedBox(height: 2),
                Text(_dayLine(day), style: context.tt.bodySmall),
                if (day.milestone)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: TagLabel('Milestone, counted for you', icon: Icons.auto_awesome_outlined),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconSquare(day.milestone ? Icons.favorite_rounded : choiceOf(dayTypes, day.type).icon, size: 40),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () {
          Haptic.light();
          onTap();
        },
        highlightColor: context.c.ink.withValues(alpha: 0.04),
        splashFactory: NoSplash.splashFactory,
        child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 56), child: child),
      ),
    ),
  );
}

class _Circle extends StatelessWidget {
  const _Circle({required this.label, required this.done, required this.color, required this.onTap});

  final String label;
  final bool done;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: Pressable(
      radius: 99,
      onTap: onTap,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? color : null,
              border: done ? null : Border.all(color: color, width: 2),
            ),
            child: done ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : null,
          ),
        ),
      ),
    ),
  );
}

class _OnlyYou extends StatelessWidget {
  const _OnlyYou();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.lock_outline_rounded, size: 13, color: context.c.muted),
        const SizedBox(width: 4),
        Flexible(
          child: Text('Only you can see this', style: context.tt.labelSmall?.copyWith(color: context.c.muted)),
        ),
      ],
    ),
  );
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({required this.item, required this.overdue});

  final Item item;
  final bool overdue;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.read<Store>();
    final date = item.date;
    final repeat = item.s('repeat', 'none');
    final once = repeat == 'none';
    final schedule = date == null ? 'No time set' : _schedule(repeat, date);
    final warn = context.tt.bodySmall?.copyWith(color: c.warn, fontWeight: FontWeight.w600);
    return _Row(
      onTap: () => editReminder(context, item: item),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
        child: Row(
          children: [
            Builder(
              builder: (button) => _Circle(
                label: 'Mark ${item.title} as done',
                done: false,
                color: overdue ? c.warn : c.accent,
                onTap: () {
                  Celebrate.hearts(button, origin: Celebrate.centerOf(button), count: 8);
                  Haptic.success();
                  store.completeReminder(item);
                  final next = item.date;
                  if (!once && next != null) toast(context, 'Done. Next one: ${dateTimeLabel(next)}');
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
                  const SizedBox(height: 2),
                  Text(overdue && once ? 'Overdue: $schedule' : schedule, style: overdue && once ? warn : context.tt.bodySmall),
                  if (overdue && !once && date != null) Text('Overdue: ${dateTimeLabel(date)}', style: warn),
                  if (item.isPrivate) const _OnlyYou(),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, size: 20, color: c.faint),
          ],
        ),
      ),
    );
  }
}

class _DoneRow extends StatelessWidget {
  const _DoneRow({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.read<Store>();
    final date = item.date;
    return _Row(
      onTap: () => editReminder(context, item: item),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
        child: Row(
          children: [
            _Circle(label: 'Mark ${item.title} as not done', done: true, color: c.accent, onTap: () => store.completeReminder(item)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.titleSmall?.copyWith(color: c.muted, decoration: TextDecoration.lineThrough, decorationColor: c.faint),
                  ),
                  if (date != null) Text(dateTimeLabel(date), style: context.tt.bodySmall?.copyWith(color: c.faint)),
                  if (item.isPrivate) const _OnlyYou(),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right_rounded, size: 20, color: c.faint),
          ],
        ),
      ),
    );
  }
}

Future<void> editDay(BuildContext context, {Item? item, String? type, String? title}) => showSheet<void>(
  context,
  title: item == null ? 'Add a special day' : 'Edit special day',
  subtitle: 'We count down to it and remind you before it comes',
  builder: (_) => _DayForm(item: item, type: type, title: title),
);

class _DayForm extends StatefulWidget {
  const _DayForm({this.item, this.type, this.title});

  final Item? item;
  final String? type;
  final String? title;

  @override
  State<_DayForm> createState() => _DayFormState();
}

class _DayFormState extends State<_DayForm> {
  late final _title = TextEditingController(text: widget.item?.title ?? widget.title ?? '');
  late final _note = TextEditingController(text: widget.item?.s('note') ?? '');
  late String _type = widget.item?.type ?? widget.type ?? 'anniversary';
  late DateTime? _date = widget.item?.date;
  late bool _yearly = widget.item?.b('yearly', true) ?? (widget.title == null && _type != 'reunion' && _type != 'trip');
  late List<int> _remind = widget.item == null || !widget.item!.data.containsKey('remind') ? [0, 1, 7] : widget.item!.ints('remind');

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
        InputField(
          controller: _title,
          label: 'Name',
          hint: '${store.partnerFirst}\'s birthday',
          icon: choiceOf(dayTypes, _type).icon,
          autofocus: item == null,
          capitalization: TextCapitalization.sentences,
        ),
        const FieldLabel('What kind of day'),
        ChoicePills(
          choices: dayTypes,
          value: _type,
          onChanged: (v) => setState(() {
            _type = v;
            if (item == null) _yearly = v != 'reunion' && v != 'trip';
          }),
        ),
        const SizedBox(height: 18),
        PickRow(
          icon: Icons.event_outlined,
          label: 'Date',
          value: _date == null ? 'Choose a date' : longDate(_date!),
          onTap: () async {
            final picked = await pickDate(context, initial: _date);
            if (picked != null) setState(() => _date = picked);
          },
        ),
        const SizedBox(height: 12),
        RowGroup(
          children: [
            ToggleRow(
              icon: Icons.event_repeat_rounded,
              title: 'Every year',
              subtitle: 'Comes back on the same date each year',
              value: _yearly,
              onChanged: (v) => setState(() => _yearly = v),
            ),
          ],
        ),
        FieldLabel('Remind me', help: _remind.isEmpty ? 'No reminders for this day. Pick one to get a nudge.' : 'We remind you at 9 AM on each day you pick'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (offset, label) in _offsets)
              Pill(
                label: label,
                selected: _remind.contains(offset),
                onTap: () => setState(() {
                  _remind = _remind.contains(offset) ? _remind.where((o) => o != offset).toList() : ([..._remind, offset]..sort());
                }),
              ),
          ],
        ),
        const SizedBox(height: 18),
        InputField(controller: _note, label: 'Note', hint: 'Optional', maxLines: 3, minLines: 1),
        FormActions(
          label: item == null ? 'Add special day' : 'Save changes',
          onSave: _save,
          onDelete: item == null
              ? null
              : () {
                  store.remove(item);
                  Navigator.of(context).pop();
                  toast(context, 'Special day deleted', action: 'Undo', onAction: () => store.restore(item));
                },
        ),
      ],
    );
  }
}

Future<void> editReminder(BuildContext context, {Item? item, String? title}) => showSheet<void>(
  context,
  title: item == null ? 'Add a reminder' : 'Edit reminder',
  subtitle: 'We remind you at the time you pick',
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
        InputField(controller: _title, label: 'Remind me to', hint: 'Order flowers', icon: Icons.notifications_none_rounded, autofocus: item == null),
        const FieldLabel('When'),
        PickRow(
          icon: Icons.schedule_rounded,
          label: 'Date and time',
          value: '${longDate(_when)}, ${clock(_when)}',
          onTap: () async {
            final picked = await pickDateTime(context, initial: _when);
            if (picked != null) setState(() => _when = picked);
          },
        ),
        Padding(
          padding: const EdgeInsets.only(left: 2, top: 6),
          child: Text('We remind you on this day, at this time.', style: context.tt.bodySmall),
        ),
        const FieldLabel('Repeat', help: 'Once, or again every day, week, month or year'),
        ChoicePills(choices: repeats, value: _repeat, onChanged: (v) => setState(() => _repeat = v)),
        Padding(
          padding: const EdgeInsets.only(left: 2, top: 10),
          child: Row(
            children: [
              Icon(Icons.repeat_rounded, size: 16, color: context.c.muted),
              const SizedBox(width: 6),
              Expanded(child: Text(_repeat == 'none' ? 'Once, ${dateTimeLabel(_when)}' : _schedule(_repeat, _when), style: context.tt.bodySmall)),
            ],
          ),
        ),
        const SizedBox(height: 18),
        InputField(controller: _note, label: 'Note', hint: 'Optional', help: 'Shown in the reminder when it comes', maxLines: 3, minLines: 1),
        if (item == null || store.isMine(item)) ...[
          const SizedBox(height: 18),
          RowGroup(
            children: [
              ToggleRow(
                icon: Icons.lock_outline_rounded,
                title: 'Only me',
                subtitle: 'A surprise? Keep it hidden from ${store.partnerFirst}.',
                value: _onlyMe,
                onChanged: (v) => setState(() => _onlyMe = v),
              ),
            ],
          ),
        ],
        FormActions(
          label: item == null ? 'Add reminder' : 'Save changes',
          onSave: _save,
          onDelete: item == null
              ? null
              : () {
                  store.remove(item);
                  Navigator.of(context).pop();
                  toast(context, 'Reminder deleted', action: 'Undo', onAction: () => store.restore(item));
                },
        ),
      ],
    );
  }
}
