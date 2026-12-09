import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/config.dart';
import '../core/dates.dart';
import '../core/usage.dart';
import '../data/store.dart';
import '../services/account.dart';
import '../services/cloud.dart';
import '../services/desktop.dart';
import '../services/media.dart';
import '../services/notifications.dart';
import '../ui/anim.dart';
import '../ui/art.dart';
import '../ui/brand.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import 'avatar.dart';
import 'distance.dart';
import 'notify_settings.dart';
import 'lock.dart' show askPasscode, newPasscode;
import 'support.dart';
import 'usage.dart' show chooseUsage;

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static bool get _phone => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _leave(BuildContext context) async {
    final account = context.read<Account>();
    Navigator.of(context).popUntil((r) => r.isFirst);
    await account.signOut();
  }

  Future<void> _delete(BuildContext context) async {
    final account = context.read<Account>();
    final navigator = Navigator.of(context);
    final ok = await confirm(
      context,
      title: 'Delete your account?',
      message: 'Your account, your sign-in and everything saved on this device are deleted. This cannot be undone.',
      action: 'Delete account',
    );
    if (!ok) return;
    final error = await account.deleteAccount();
    if (error != null) {
      if (context.mounted) toast(context, error);
      return;
    }
    navigator.popUntil((r) => r.isFirst);
  }

  Future<void> _disconnect(BuildContext context, Store store, Cloud cloud) async {
    final ok = await confirm(
      context,
      title: 'Disconnect from ${store.partnerFirst}?',
      message: 'New changes stop syncing between your phones. You keep a copy of everything you shared so far.',
      action: 'Disconnect',
    );
    if (!ok) return;
    final error = await cloud.leave();
    if (error != null && context.mounted) toast(context, error);
  }

  Future<void> _passcode(BuildContext context, Store store) async {
    if (store.hasPasscode && !await askPasscode(context, title: 'Enter your current passcode')) return;
    if (!context.mounted) return;
    final code = await newPasscode(context);
    if (code == null) return;
    store.setPasscode(code);
    if (context.mounted) toast(context, 'Passcode saved');
  }

  Future<void> _removePasscode(BuildContext context, Store store) async {
    if (!await askPasscode(context)) return;
    store.setPasscode(null);
    if (context.mounted) toast(context, 'Passcode removed');
  }

  Future<void> _notifications(BuildContext context, Store store, Notifications notifications, bool on) async {
    store.notificationsOn = on;
    if (!on) {
      await notifications.cancelAll();
      return;
    }
    final allowed = await notifications.requestPermission();
    await notifications.reschedule();
    if (!allowed && context.mounted) toast(context, 'Allow notifications for Ourly in system settings');
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cloud = context.watch<Cloud>();
    final account = context.read<Account>();
    final notifications = context.read<Notifications>();
    final c = context.c;
    final name = store.partnerFirst;
    final since = store.since;
    final days = store.daysTogether;
    final syncOn = Cloud.on && !store.isDemo;
    final alerts = notifications.supported;
    final phone = _phone;

    RowItem? status;
    var pairCard = false;
    var connected = false;
    if (!context.feature('pairing') && !cloud.paired) {
      status = RowItem(icon: Icons.visibility_off_outlined, title: 'Private to you', subtitle: '$name never gets an invite or a message from Ourly');
    } else if (!syncOn) {
      status = const RowItem(icon: Icons.smartphone_rounded, title: 'Saved on this device', subtitle: 'Syncing between two phones is not available here');
    } else if (cloud.paired) {
      connected = true;
      status = RowItem(icon: Icons.link_rounded, title: 'Connected with ${store.partnerName}', subtitle: 'What you share stays in sync on both phones');
    } else {
      pairCard = true;
    }

    final syncError = cloud.state == SyncState.error;

    return AppPage(
      title: 'Settings',
      intro: 'Your profile, sharing, how Ourly looks and who can open it.',
      children: [
        Section(
          title: 'You and $name',
          top: 0,
          child: RowGroup(
            indent: 68,
            children: [
              RowItem(
                leading: const PersonAvatar(me: true, size: 40),
                title: store.myName.isEmpty ? 'You' : store.myName,
                subtitle: 'Change your name and details',
                onTap: () => _editProfile(context, me: true),
              ),
              RowItem(
                leading: const _Lead(Icons.face_retouching_natural_rounded),
                title: 'Your picture',
                subtitle: store.solo ? 'An emoji face or a photo' : 'An emoji face or a photo. $name sees it too',
                onTap: () => openAvatarStudio(context),
              ),
              RowItem(
                leading: const PersonAvatar(me: false, size: 40),
                title: store.partnerName,
                subtitle: store.paired ? 'Change what you call $name' : 'Change their name, photo and what you call them',
                onTap: () => _editProfile(context, me: false),
              ),
              RowItem(
                leading: const _Lead(Icons.favorite_border_rounded),
                title: 'Together since',
                subtitle: days == null ? 'Add the day you got together to count your days' : 'Counts your days together. ${groupDigits(days)} so far',
                value: since == null ? 'Not set' : longDate(since),
                trailing: since == null
                    ? null
                    : RoundButton(icon: Icons.close_rounded, tooltip: 'Clear the date', size: 44, plain: true, color: c.muted, onTap: () => store.since = null),
                onTap: () async {
                  final picked = await pickDate(context, initial: since, last: DateTime.now());
                  if (picked != null) store.since = picked;
                },
              ),
              if (context.feature('distance'))
                RowItem(
                  leading: const _Lead(Icons.public_rounded),
                  title: 'Long distance',
                  subtitle: 'Both clocks, the weather and the countdown to your next visit',
                  onTap: () => open(context, const DistanceScreen()),
                ),
            ],
          ),
        ),
        Section(
          title: 'Your partner',
          subtitle: 'Who uses Ourly and how it stays in sync',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RowGroup(
                children: [
                  RowItem(
                    icon: store.solo ? Icons.person_outline_rounded : Icons.people_outline_rounded,
                    title: 'How you use Ourly',
                    subtitle: 'Choose if only you use it or you share it with $name',
                    value: Usage.title(store.solo ? Usage.solo : Usage.together),
                    onTap: () => chooseUsage(context),
                  ),
                  ?status,
                  if (syncOn)
                    RowItem(
                      icon: switch (cloud.state) {
                        SyncState.syncing => Icons.sync_rounded,
                        SyncState.error => Icons.cloud_off_rounded,
                        _ => Icons.cloud_done_outlined,
                      },
                      iconColor: syncError ? c.warn : null,
                      title: switch (cloud.state) {
                        SyncState.syncing => 'Syncing',
                        SyncState.error => 'Sync paused',
                        SyncState.signedOut => 'Signed out',
                        _ => 'Up to date',
                      },
                      subtitle: syncError
                          ? (cloud.lastError ?? 'Tap Sync now to try again')
                          : cloud.lastSynced == null
                          ? 'Your changes sync on their own'
                          : 'Last synced ${ago(cloud.lastSynced!)}',
                      trailing: RoundButton(icon: Icons.refresh_rounded, tooltip: 'Sync now', size: 44, onTap: cloud.sync),
                    ),
                  if (connected)
                    RowItem(
                      icon: Icons.link_off_rounded,
                      title: 'Disconnect from $name',
                      subtitle: 'Stop syncing with their phone',
                      danger: true,
                      onTap: () => _disconnect(context, store, cloud),
                    ),
                ],
              ),
              if (pairCard) ...[const SizedBox(height: 12), _PairCard(cloud: cloud, name: name)],
            ],
          ),
        ),
        Section(
          title: 'Appearance',
          subtitle: 'How Ourly looks on this device',
          child: Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Label('Theme', 'Automatic follows the light or dark setting of your device'),
                const SizedBox(height: 12),
                Segments<ThemeMode>(
                  items: const [(ThemeMode.light, 'Light'), (ThemeMode.dark, 'Dark'), (ThemeMode.system, 'Automatic')],
                  value: store.themeMode,
                  onChanged: (m) => store.themeMode = m,
                ),
                const SizedBox(height: 16),
                Divider(color: c.line),
                const SizedBox(height: 16),
                _Label(
                  'Your colour',
                  store.solo ? 'Used for buttons, highlights and the glow behind everything' : '${store.partnerFirst} can see it and use it too',
                ),
                const SizedBox(height: 12),
                _Colours(
                  selected: store.usePartnerColour && store.partnerColour != null && !store.solo ? '' : store.accent,
                  onChanged: (id) {
                    store.accent = id;
                    store.usePartnerColour = false;
                  },
                ),
                if (!store.solo && store.partnerColour != null) ...[
                  const SizedBox(height: 16),
                  Divider(color: c.line),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _Dot(accentOf(store.partnerColour!)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Use ${store.partnerFirst}\'s colour', style: context.tt.titleSmall),
                            Text('${accentOf(store.partnerColour!).name}. It changes when ${store.partnerFirst} changes it.', style: context.tt.bodySmall),
                          ],
                        ),
                      ),
                      Switch(value: store.usePartnerColour, onChanged: (on) => store.usePartnerColour = on),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        if (alerts || phone)
          Section(
            title: alerts && phone ? 'Notifications and vibration' : (alerts ? 'Notifications' : 'Vibration'),
            child: RowGroup(
              children: [
                if (alerts)
                  ToggleRow(
                    icon: Icons.notifications_none_rounded,
                    title: 'Reminders and special days',
                    subtitle: 'Get a notification before special days and when a reminder is due',
                    value: store.notificationsOn,
                    onChanged: (on) => _notifications(context, store, notifications, on),
                  ),
                if (alerts && !store.solo)
                  RowItem(
                    icon: Icons.tune_rounded,
                    title: 'Alerts from $name',
                    subtitle: 'Choose which ones you get, and set quiet hours',
                    onTap: () => open(context, const NotifySettingsPage()),
                  ),
                if (phone)
                  ToggleRow(
                    icon: Icons.vibration_rounded,
                    title: 'Vibration',
                    subtitle: 'Vibrate a little when you tap',
                    value: store.hapticsOn,
                    onChanged: (on) => store.hapticsOn = on,
                  ),
              ],
            ),
          ),
        Section(
          title: 'Privacy',
          child: RowGroup(
            children: [
              RowItem(
                icon: Icons.lock_outline_rounded,
                title: store.hasPasscode ? 'Change passcode' : 'Set a passcode',
                subtitle: 'A 4-digit code that keeps your locked memories hidden',
                onTap: () => _passcode(context, store),
              ),
              if (store.hasPasscode) ...[
                ToggleRow(
                  icon: Icons.phonelink_lock_rounded,
                  title: 'Lock the app',
                  subtitle: 'Ask for the passcode when Ourly opens and each time you come back to it',
                  value: store.lockOnOpen,
                  onChanged: (on) => store.lockOnOpen = on,
                ),
                RowItem(
                  icon: Icons.lock_open_rounded,
                  title: 'Remove passcode',
                  subtitle: 'Turns the lock off. You can set a new passcode any time',
                  danger: true,
                  onTap: () => _removePasscode(context, store),
                ),
              ],
            ],
          ),
        ),
        if (Desktop.isDesktop)
          Section(
            title: 'Desktop',
            child: RowGroup(
              children: [
                RowItem(
                  icon: Icons.picture_in_picture_alt_outlined,
                  title: 'Desktop widget',
                  subtitle: 'Shrink Ourly to a small card that stays on top of other windows',
                  onTap: () {
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    Desktop.setMini(true);
                  },
                ),
              ],
            ),
          ),
        Section(
          title: 'Help',
          child: RowGroup(
            children: [
              RowItem(
                icon: Icons.help_outline_rounded,
                title: 'Get help',
                subtitle: 'Answers to common questions, or send us a message',
                onTap: () => open(context, const SupportScreen()),
              ),
            ],
          ),
        ),
        Section(
          title: 'Account',
          child: RowGroup(
            children: [
              if (!store.isDemo)
                RowItem(
                  icon: Icons.password_rounded,
                  title: 'Change password',
                  subtitle: account.email.isEmpty ? 'Pick a new password for signing in' : 'Pick a new password. Signed in as ${account.email}',
                  onTap: () =>
                      showSheet<void>(context, title: 'Change password', subtitle: 'Use it the next time you sign in', builder: (_) => const _PasswordForm()),
                ),
              RowItem(
                icon: Icons.logout_rounded,
                title: store.isDemo ? 'Leave the demo' : 'Sign out',
                subtitle: store.isDemo
                    ? 'Close the demo and remove the sample couple from this device'
                    : 'Sign out on this device. You can sign in again any time',
                onTap: () => _leave(context),
              ),
              if (!store.isDemo)
                RowItem(
                  icon: Icons.delete_outline_rounded,
                  title: 'Delete account',
                  subtitle: 'Remove your account and everything in it for good',
                  danger: true,
                  onTap: () => _delete(context),
                ),
            ],
          ),
        ),
        const SizedBox(height: 36),
        const Center(child: Logo(size: 40)),
        const SizedBox(height: 10),
        Text(
          '${AppConfig.appName} ${AppConfig.version}',
          textAlign: TextAlign.center,
          style: context.tt.labelMedium?.copyWith(color: c.muted),
        ),
        const SizedBox(height: 2),
        Text(AppConfig.tagline, textAlign: TextAlign.center, style: context.tt.bodySmall),
      ],
    );
  }
}

void _editProfile(BuildContext context, {required bool me}) {
  final store = context.read<Store>();
  showSheet<void>(
    context,
    title: me ? 'Your profile' : store.partnerName,
    subtitle: me
        ? 'Your name and photo'
        : store.paired
        ? '${store.partnerFirst} sets their own name and photo'
        : 'Their name, photo and what you call them',
    builder: (_) => _ProfileForm(me: me),
  );
}

class _Lead extends StatelessWidget {
  const _Lead(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => SizedBox(width: 40, child: Center(child: IconSquare(icon, size: 36)));
}

class _Label extends StatelessWidget {
  const _Label(this.title, this.help);

  final String title;
  final String help;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: context.tt.titleSmall),
      const SizedBox(height: 2),
      Text(help, style: context.tt.bodySmall),
    ],
  );
}

class _Dot extends StatelessWidget {
  const _Dot(this.accent, {this.selected = false});

  final Accent accent;
  static const size = 40.0;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AnimatedContainer(
      duration: Motion.fast,
      width: size,
      height: size,
      padding: EdgeInsets.all(selected ? 3 : 0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: selected ? c.ink : Colors.transparent, width: 2),
      ),
      child: Grainy(
        circle: true,
        amount: 0.28,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [accent.primary, accent.secondary]),
            boxShadow: [BoxShadow(color: accent.primary.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 5), spreadRadius: -4)],
          ),
          child: selected ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _Colours extends StatelessWidget {
  const _Colours({required this.selected, required this.onChanged});

  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        for (final a in accents)
          Expanded(
            child: Semantics(
              button: true,
              selected: a.id == selected,
              label: '${a.name} colour',
              excludeSemantics: true,
              child: Pressable(
                onTap: () => onChanged(a.id),
                radius: 14,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      _Dot(a, selected: a.id == selected),
                      const SizedBox(height: 6),
                      Text(
                        a.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.tt.labelSmall?.copyWith(
                          color: a.id == selected ? c.ink : c.muted,
                          fontWeight: a.id == selected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ProfileForm extends StatefulWidget {
  const _ProfileForm({required this.me});

  final bool me;

  @override
  State<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends State<_ProfileForm> {
  late final TextEditingController _name;
  late final TextEditingController _nick;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final store = context.read<Store>();
    _name = TextEditingController(text: widget.me ? store.myName : store.partnerProfile?.s('name') ?? '');
    _nick = TextEditingController(text: store.profile.s('nick'));
  }

  @override
  void dispose() {
    _name.dispose();
    _nick.dispose();
    super.dispose();
  }

  bool get _ownsPhoto => widget.me || !context.read<Store>().paired;

  Future<void> _photo() async {
    final store = context.read<Store>();
    final media = context.read<Media>();
    setState(() => _busy = true);
    final ids = await media.pick(single: true);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ids.isEmpty) return;
    final target = widget.me ? store.profile : store.ensurePartnerProfile();
    final old = target.s('photo');
    store.update(target, {'photo': ids.first});
    if (old.isNotEmpty) media.remove(old);
  }

  void _removePhoto() {
    final store = context.read<Store>();
    final target = widget.me ? store.profile : store.ensurePartnerProfile();
    final old = target.s('photo');
    if (old.isEmpty) return;
    store.update(target, {'photo': null});
    context.read<Media>().remove(old);
  }

  void _save() {
    final store = context.read<Store>();
    final name = _name.text.trim();
    if (widget.me) {
      if (name.isEmpty) {
        toast(context, 'Enter your name');
        return;
      }
      store.update(store.profile, {'name': name});
    } else {
      if (!store.paired) store.update(store.ensurePartnerProfile(), {'name': name});
      final nick = _nick.text.trim();
      store.update(store.profile, {'nick': nick.isEmpty ? null : nick});
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final target = widget.me ? store.profile : store.partnerProfile;
    final hasPhoto = (target?.s('photo') ?? '').isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: PersonAvatar(me: widget.me, size: 88)),
        if (_ownsPhoto) ...[
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              SecondaryButton(
                label: hasPhoto ? 'Change photo' : 'Add a photo',
                icon: Icons.photo_camera_outlined,
                expand: false,
                height: 44,
                onPressed: _busy ? null : _photo,
              ),
              if (hasPhoto) SecondaryButton(label: 'Remove photo', expand: false, height: 44, color: c.bad, onPressed: _removePhoto),
            ],
          ),
        ],
        const SizedBox(height: 20),
        if (widget.me || !store.paired)
          InputField(
            controller: _name,
            label: widget.me ? 'Your name' : 'Their name',
            icon: Icons.person_outline_rounded,
            capitalization: TextCapitalization.words,
            action: widget.me ? TextInputAction.done : TextInputAction.next,
            onSubmitted: widget.me ? (_) => _save() : null,
          ),
        if (!widget.me) ...[
          if (!store.paired) const SizedBox(height: 14),
          InputField(
            controller: _nick,
            label: 'What you call them',
            hint: store.partnerProfile?.s('name'),
            help: 'Shown in Ourly instead of their name. Leave it empty to use their name.',
            icon: Icons.favorite_border_rounded,
            capitalization: TextCapitalization.words,
            action: TextInputAction.done,
            onSubmitted: (_) => _save(),
          ),
        ],
        FormActions(onSave: _save, label: 'Save changes'),
      ],
    );
  }
}

class _PairCard extends StatelessWidget {
  const _PairCard({required this.cloud, required this.name});

  final Cloud cloud;
  final String name;

  void _copy(BuildContext context, String code) {
    Clipboard.setData(ClipboardData(text: code));
    toast(context, 'Code copied');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final code = cloud.joinCode ?? '';
    return Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Connect with $name', style: context.tt.titleMedium),
          const SizedBox(height: 2),
          Text('Give $name your code, or enter the code from their phone. Once you are connected, what you share stays in sync.', style: context.tt.bodySmall),
          const SizedBox(height: 16),
          Semantics(
            button: code.isNotEmpty,
            label: code.isEmpty ? 'Getting your code' : 'Your code is $code. Tap to copy it',
            excludeSemantics: true,
            child: Pressable(
              onTap: code.isEmpty ? null : () => _copy(context, code),
              radius: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(color: c.sunken, borderRadius: BorderRadius.circular(14)),
                child: Column(
                  children: [
                    Text('Your code', style: context.tt.labelMedium?.copyWith(color: c.muted)),
                    const SizedBox(height: 6),
                    if (code.isEmpty)
                      const Skeleton(width: 150, height: 34)
                    else
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(code, style: context.tt.headlineLarge?.copyWith(fontSize: 34, letterSpacing: 6, height: 1.1)),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(Icons.copy_rounded, size: 18, color: c.muted),
                        ],
                      ),
                    const SizedBox(height: 6),
                    Text(code.isEmpty ? 'Getting your code' : 'Tap the code to copy it', style: context.tt.bodySmall),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  label: 'Enter $name\'s code',
                  icon: Icons.link_rounded,
                  height: 50,
                  onPressed: () => showSheet<void>(
                    context,
                    title: 'Enter $name\'s code',
                    subtitle: 'Find it on their phone in Settings, under Your partner',
                    builder: (_) => const _JoinForm(),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              RoundButton(
                icon: Icons.autorenew_rounded,
                tooltip: 'Make a new code',
                size: 50,
                onTap: () async {
                  final error = await cloud.newCode();
                  if (error != null && context.mounted) toast(context, error);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _JoinForm extends StatefulWidget {
  const _JoinForm();

  @override
  State<_JoinForm> createState() => _JoinFormState();
}

class _JoinFormState extends State<_JoinForm> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _code.text.trim();
    if (code.length < 4) {
      setState(() => _error = 'Enter the code your partner shared');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await context.read<Cloud>().join(code);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
      return;
    }
    Navigator.of(context).pop();
    toast(context, 'You are connected');
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InputField(
        controller: _code,
        label: 'Their code',
        icon: Icons.vpn_key_outlined,
        autofocus: true,
        capitalization: TextCapitalization.characters,
        action: TextInputAction.done,
        onSubmitted: (_) => _join(),
        error: _error,
      ),
      FormActions(onSave: _join, label: 'Connect', loading: _busy),
    ],
  );
}

class _PasswordForm extends StatefulWidget {
  const _PasswordForm();

  @override
  State<_PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends State<_PasswordForm> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await context.read<Account>().changePassword(_current.text, _next.text);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
      return;
    }
    Navigator.of(context).pop();
    toast(context, 'Password changed');
  }

  @override
  Widget build(BuildContext context) {
    final local = !context.read<Account>().cloudMode;
    return AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (local) ...[
            InputField(
              controller: _current,
              label: 'Current password',
              icon: Icons.lock_outline_rounded,
              obscure: true,
              capitalization: TextCapitalization.none,
              action: TextInputAction.next,
              autofill: const [AutofillHints.password],
            ),
            const SizedBox(height: 14),
          ],
          InputField(
            controller: _next,
            label: 'New password',
            help: 'At least 8 characters',
            icon: Icons.lock_rounded,
            obscure: true,
            capitalization: TextCapitalization.none,
            action: TextInputAction.done,
            autofill: const [AutofillHints.newPassword],
            onSubmitted: (_) => _save(),
            error: _error,
          ),
          FormActions(onSave: _save, label: 'Change password', loading: _busy),
        ],
      ),
    );
  }
}
