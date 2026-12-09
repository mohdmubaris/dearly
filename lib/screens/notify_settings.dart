import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../services/notifications.dart';
import '../services/push.dart';
import '../ui/anim.dart';
import '../ui/kit.dart';
import '../ui/style.dart';

extension NotifyPrefsStore on Store {
  Map<String, dynamic> get pushPrefs => signedIn ? profile.map('push') : const {};

  bool pushOn(String key, {bool fallback = true}) {
    final value = pushPrefs[key];
    return value is bool ? value : fallback;
  }

  String pushTime(String key, String fallback) {
    final value = pushPrefs[key];
    return value is String && RegExp(r'^\d{2}:\d{2}$').hasMatch(value) ? value : fallback;
  }

  void setPush(Map<String, dynamic> changes) {
    if (!signedIn) return;
    update(profile, {
      'push': {...pushPrefs, ...changes, 'offset': DateTime.now().timeZoneOffset.inMinutes},
    });
  }
}

const _partnerKinds = <(String, String, IconData)>[
  ('messages', 'Messages', Icons.chat_bubble_outline_rounded),
  ('love', 'Love taps and touches', Icons.favorite_border_rounded),
  ('notes', 'Notes', Icons.sticky_note_2_outlined),
  ('question', "Today's question", Icons.help_outline_rounded),
  ('moods', 'Moods', Icons.mood_rounded),
  ('listen', 'Listen together', Icons.headphones_rounded),
  ('care', 'Care requests', Icons.spa_outlined),
];

String _hint(String key, String name) => switch (key) {
  'messages' => 'When $name writes to you',
  'love' => 'Hearts, hugs, kisses and touches from $name',
  'notes' => 'When $name pins a note for you',
  'question' => "When $name answers today's question",
  'moods' => 'When $name shares how they feel',
  'listen' => 'When $name wants to listen with you',
  'care' => 'When $name could use some care',
  _ => '',
};

class NotifySettingsPage extends StatelessWidget {
  const NotifySettingsPage({super.key});

  Future<void> _device(BuildContext context, Store store, bool on) async {
    final notifications = context.read<Notifications>();
    store.notificationsOn = on;
    if (!on) {
      await notifications.cancelAll();
      await Push.instance.refresh();
      return;
    }
    final allowed = await notifications.requestPermission();
    await notifications.reschedule();
    await Push.instance.refresh();
    if (!allowed && context.mounted) toast(context, 'Allow notifications for Ourly in system settings');
  }

  Future<void> _time(BuildContext context, Store store, String key, String current) async {
    final parts = current.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
    );
    if (picked == null) return;
    store.setPush({key: _stamp(picked)});
  }

  static String _stamp(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static String _label(BuildContext context, String stamp) {
    final parts = stamp.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])).format(context);
  }

  Widget? _status(Store store, String name) {
    if (store.solo || store.isDemo) return null;
    if (!Push.supported) {
      return Callout(
        icon: Icons.phone_iphone_rounded,
        title: 'Instant alerts live on your phone',
        body: 'On this device you see news from $name while Ourly is open.',
      );
    }
    if (!Push.instance.live) {
      return const Callout(
        icon: Icons.notifications_paused_outlined,
        title: 'Alerts while Ourly is open',
        body: 'Instant alerts are not switched on for this version of Ourly yet. Reminders still arrive on time.',
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final name = store.partnerFirst;
    final couple = !store.solo;
    final device = store.notificationsOn;
    final quiet = store.pushOn('quiet', fallback: false);
    final from = store.pushTime('quiet_from', '22:00');
    final until = store.pushTime('quiet_to', '08:00');
    final status = _status(store, name);
    var order = 0;

    return AppPage(
      title: 'Notifications',
      intro: couple ? 'Choose what Ourly tells you about. Your choices follow you to every phone you use.' : 'Choose what Ourly reminds you about.',
      children: [
        FadeIn(
          index: order++,
          child: _Preview(name: name, on: device, quiet: quiet, solo: !couple),
        ),
        if (status != null)
          FadeIn(
            index: order++,
            child: Padding(padding: const EdgeInsets.only(top: 16), child: status),
          ),
        FadeIn(
          index: order++,
          child: Section(
            title: 'This device',
            top: 22,
            child: RowGroup(
              children: [
                ToggleRow(
                  icon: Icons.notifications_none_rounded,
                  title: 'Notifications on this device',
                  subtitle: device ? 'Ourly can alert you here' : 'Nothing will alert you on this device. Your other phones keep their own setting.',
                  value: device,
                  onChanged: (on) => _device(context, store, on),
                ),
              ],
            ),
          ),
        ),
        if (couple)
          FadeIn(
            index: order++,
            child: Section(
              title: 'From $name',
              child: RowGroup(
                children: [
                  for (final (key, title, icon) in _partnerKinds)
                    ToggleRow(icon: icon, title: title, subtitle: _hint(key, name), value: store.pushOn(key), onChanged: (on) => store.setPush({key: on})),
                ],
              ),
            ),
          ),
        FadeIn(
          index: order++,
          child: Section(
            title: 'From Ourly',
            child: RowGroup(
              children: [
                ToggleRow(
                  icon: Icons.event_outlined,
                  title: 'Reminders and special days',
                  subtitle: 'Before birthdays and special days, and when a reminder is due',
                  value: store.pushOn('reminders'),
                  onChanged: (on) => store.setPush({'reminders': on}),
                ),
              ],
            ),
          ),
        ),
        if (couple)
          FadeIn(
            index: order++,
            child: Section(
              title: 'Quiet hours',
              child: RowGroup(
                children: [
                  ToggleRow(
                    icon: Icons.bedtime_outlined,
                    title: 'Quiet hours',
                    subtitle: 'Alerts still arrive, just without a sound',
                    value: quiet,
                    onChanged: (on) => store.setPush({'quiet': on}),
                  ),
                  if (quiet) ...[
                    RowItem(
                      icon: Icons.nights_stay_outlined,
                      title: 'From',
                      value: _label(context, from),
                      onTap: () => _time(context, store, 'quiet_from', from),
                    ),
                    RowItem(
                      icon: Icons.wb_sunny_outlined,
                      title: 'Until',
                      value: _label(context, until),
                      onTap: () => _time(context, store, 'quiet_to', until),
                    ),
                    ToggleRow(
                      icon: Icons.priority_high_rounded,
                      title: 'Let urgent touches through',
                      subtitle: "An 'I need you' touch from $name still makes a sound",
                      value: store.pushOn('urgent'),
                      onChanged: (on) => store.setPush({'urgent': on}),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.name, required this.on, required this.quiet, required this.solo});

  final String name;
  final bool on;
  final bool quiet;
  final bool solo;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final title = solo ? 'Ourly' : name;
    final body = !on
        ? 'Notifications are off on this device'
        : solo
        ? 'Anniversary in 7 days. A little time to plan something lovely.'
        : '$name sent you a hug';
    final bubble = AnimatedOpacity(
      duration: Motion.medium,
      opacity: on ? 1 : 0.55,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.edge),
          boxShadow: c.lift,
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(gradient: c.gradient, borderRadius: BorderRadius.circular(11)),
              child: Icon(on ? Icons.favorite_rounded : Icons.notifications_off_rounded, color: c.onAccent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
                      ),
                      Text('now', style: context.tt.bodySmall?.copyWith(color: c.faint)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  AnimatedSwitcher(
                    duration: Motion.medium,
                    child: Text(
                      body,
                      key: ValueKey(body),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.bodyMedium?.copyWith(color: c.muted),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      decoration: BoxDecoration(
        gradient: c.wash,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.edge),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Looping(
            duration: const Duration(seconds: 5),
            child: bubble,
            builder: (context, t, child) => Transform.translate(offset: Offset(0, math.sin(t * math.pi * 2) * 3), child: child),
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: Motion.medium,
            child: Row(
              key: ValueKey('$on$quiet'),
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(!on ? Icons.do_not_disturb_on_outlined : (quiet ? Icons.bedtime_outlined : Icons.volume_up_outlined), size: 16, color: c.muted),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    !on
                        ? 'Turn notifications on to hear from ${solo ? 'Ourly' : name}'
                        : (quiet ? 'Quiet hours make alerts arrive silently' : 'Alerts arrive with a sound'),
                    textAlign: TextAlign.center,
                    style: context.tt.bodySmall?.copyWith(color: c.muted),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
