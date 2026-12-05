import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/config.dart';
import '../core/dates.dart';
import '../data/store.dart';
import '../services/account.dart';
import '../services/cloud.dart';
import '../services/desktop.dart';
import '../services/media.dart';
import '../services/notifications.dart';
import '../ui/glass.dart';
import '../ui/logo.dart';
import '../ui/motion.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';
import 'distance.dart';
import 'lock.dart';
import 'support.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static bool get _phone =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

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
      message: 'Your sign-in and everything saved on this device will be removed. This cannot be undone.',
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

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cloud = context.watch<Cloud>();
    final account = context.read<Account>();
    final notifications = context.read<Notifications>();
    final d = context.d;
    final since = store.since;
    final days = store.daysTogether;

    Widget gap([double h = 10]) => SizedBox(height: h);

    return Screen(
      title: 'Settings',
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 6, 16, 40 + MediaQuery.paddingOf(context).bottom),
        children: [
          Glass(
            gradient: d.wash,
            padding: const EdgeInsets.fromLTRB(12, 20, 12, 18),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _Person(
                        me: true,
                        name: store.myName.isEmpty ? 'You' : store.myName,
                        onTap: () => _editProfile(context, me: true),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Beat(child: Icon(Icons.favorite_rounded, color: d.primary, size: 26)),
                    ),
                    Expanded(
                      child: _Person(
                        me: false,
                        name: store.partnerName,
                        onTap: () => _editProfile(context, me: false),
                      ),
                    ),
                  ],
                ),
                if (days != null) ...[
                  gap(14),
                  Text('${CountUp.format(days)} days together', style: context.tt.titleSmall?.copyWith(color: d.muted)),
                ],
              ],
            ),
          ),
          gap(12),
          PickerTile(
            icon: Icons.favorite_rounded,
            label: 'Together since',
            value: since == null ? 'Add the day' : longDate(since),
            onTap: () async {
              final picked = await pickDate(context, initial: since, last: DateTime.now());
              if (picked != null) store.since = picked;
            },
            onClear: since == null ? null : () => store.since = null,
          ),
          if (context.feature('distance')) ...[
            gap(),
            Tile(
              leading: const IconBubble(Icons.public_rounded),
              title: 'Long distance',
              subtitle: 'Cities, clocks and the miles between',
              trailing: Icon(Icons.chevron_right_rounded, color: d.faint),
              onTap: () => open(context, const DistanceScreen()),
            ),
          ],

          const SectionTitle('Your partner'),
          if (!Cloud.on || store.isDemo)
            const Tile(
              leading: IconBubble(Icons.smartphone_rounded),
              title: 'Saved on this device',
              subtitle: 'Sync between two phones is off here',
            )
          else if (cloud.paired)
            Tile(
              leading: const IconBubble(Icons.link_rounded, solid: true),
              title: 'Connected with ${store.partnerName}',
              subtitle: 'Everything you share syncs',
              trailing: SoftButton(
                label: 'Disconnect',
                height: 38,
                ghost: true,
                color: d.bad,
                onPressed: () async {
                  final ok = await confirm(
                    context,
                    title: 'Disconnect from ${store.partnerFirst}?',
                    message: 'You keep a copy of what you shared. New changes stop syncing.',
                    action: 'Disconnect',
                  );
                  if (!ok) return;
                  final error = await cloud.leave();
                  if (error != null && context.mounted) toast(context, error);
                },
              ),
            )
          else
            _PairCard(cloud: cloud),

          if (Cloud.on && !store.isDemo) ...[
            gap(),
            Tile(
              leading: IconBubble(
                switch (cloud.state) {
                  SyncState.syncing => Icons.sync_rounded,
                  SyncState.error => Icons.cloud_off_rounded,
                  _ => Icons.cloud_done_rounded,
                },
                color: cloud.state == SyncState.error ? d.warn : null,
              ),
              title: switch (cloud.state) {
                SyncState.syncing => 'Syncing',
                SyncState.error => 'Sync paused',
                SyncState.signedOut => 'Signed out',
                _ => 'Up to date',
              },
              subtitle: cloud.state == SyncState.error
                  ? cloud.lastError
                  : cloud.lastSynced == null
                  ? null
                  : 'Last synced ${ago(cloud.lastSynced!).toLowerCase()}',
              trailing: IconBtn(icon: Icons.refresh_rounded, tooltip: 'Sync now', size: 38, onTap: cloud.sync),
            ),
          ],

          const SectionTitle('Appearance'),
          Glass(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Segmented<ThemeMode>(
                  options: const [(ThemeMode.system, 'Auto'), (ThemeMode.light, 'Light'), (ThemeMode.dark, 'Dark')],
                  value: store.themeMode,
                  onChanged: (m) => store.themeMode = m,
                ),
                gap(16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final a in accents)
                      Semantics(
                        button: true,
                        selected: a.id == store.accent,
                        label: a.name,
                        child: Tooltip(
                          message: a.name,
                          child: Tap(
                            onTap: () => store.accent = a.id,
                            radius: 99,
                            child: AnimatedContainer(
                              duration: Motion.medium,
                              curve: Motion.spring,
                              width: 44,
                              height: 44,
                              padding: EdgeInsets.all(a.id == store.accent ? 3 : 0),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: a.id == store.accent ? a.primary : Colors.transparent,
                                  width: 2.5,
                                ),
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [a.primary, a.secondary],
                                  ),
                                ),
                                child: a.id == store.accent
                                    ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
                                    : null,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          if (notifications.supported || _phone) const SectionTitle('Alerts'),
          if (notifications.supported)
            SwitchTile(
              icon: Icons.notifications_rounded,
              label: 'Reminders and special days',
              value: store.notificationsOn,
              onChanged: (on) async {
                store.notificationsOn = on;
                if (!on) {
                  await notifications.cancelAll();
                  return;
                }
                final allowed = await notifications.requestPermission();
                await notifications.reschedule();
                if (!allowed && context.mounted) toast(context, 'Allow notifications for Dearly in system settings');
              },
            ),
          if (_phone) ...[
            gap(),
            SwitchTile(
              icon: Icons.vibration_rounded,
              label: 'Vibration',
              value: store.hapticsOn,
              onChanged: (on) => store.hapticsOn = on,
            ),
          ],

          const SectionTitle('Privacy'),
          Tile(
            leading: const IconBubble(Icons.lock_rounded),
            title: store.hasPasscode ? 'Change passcode' : 'Set a passcode',
            subtitle: 'Protects the vault',
            trailing: Icon(Icons.chevron_right_rounded, color: d.faint),
            onTap: () => _passcode(context, store),
          ),
          if (store.hasPasscode) ...[
            gap(),
            SwitchTile(
              icon: Icons.phonelink_lock_rounded,
              label: 'Lock Dearly when I leave',
              value: store.lockOnOpen,
              onChanged: (on) => store.lockOnOpen = on,
            ),
            gap(),
            Tile(
              leading: IconBubble(Icons.lock_open_rounded, color: d.bad),
              title: 'Remove passcode',
              onTap: () => _removePasscode(context, store),
            ),
          ],

          if (Desktop.isDesktop) ...[
            const SectionTitle('Desktop'),
            Tile(
              leading: const IconBubble(Icons.picture_in_picture_alt_rounded),
              title: 'Mini widget',
              subtitle: 'A small card that stays on top',
              trailing: Icon(Icons.chevron_right_rounded, color: d.faint),
              onTap: () {
                Navigator.of(context).popUntil((r) => r.isFirst);
                Desktop.setMini(true);
              },
            ),
          ],

          const SectionTitle('Help'),
          Tile(
            leading: const IconBubble(Icons.support_agent_rounded),
            title: 'Help and support',
            trailing: Icon(Icons.chevron_right_rounded, color: d.faint),
            onTap: () => open(context, const SupportScreen()),
          ),

          const SectionTitle('Account'),
          if (!store.isDemo) ...[
            Tile(
              leading: const IconBubble(Icons.alternate_email_rounded),
              title: account.email.isEmpty ? 'Signed in' : account.email,
              subtitle: 'Change password',
              trailing: Icon(Icons.chevron_right_rounded, color: d.faint),
              onTap: () => showSheet<void>(context, title: 'Change password', builder: (_) => const _PasswordForm()),
            ),
            gap(),
          ],
          Tile(
            leading: const IconBubble(Icons.logout_rounded),
            title: store.isDemo ? 'Leave the demo' : 'Sign out',
            onTap: () => _leave(context),
          ),
          if (!store.isDemo) ...[
            gap(),
            Tile(
              leading: IconBubble(Icons.delete_forever_rounded, color: d.bad),
              title: 'Delete account',
              onTap: () => _delete(context),
            ),
          ],

          gap(30),
          const Center(child: Logo(size: 44)),
          gap(10),
          Text(
            '${AppConfig.appName} ${AppConfig.version}',
            textAlign: TextAlign.center,
            style: context.tt.labelMedium?.copyWith(color: d.muted),
          ),
          Text(AppConfig.tagline, textAlign: TextAlign.center, style: context.tt.bodySmall),
        ],
      ),
    );
  }
}

void _editProfile(BuildContext context, {required bool me}) {
  final store = context.read<Store>();
  showSheet<void>(
    context,
    title: me ? 'You' : store.partnerName,
    builder: (_) => _ProfileForm(me: me),
  );
}

class _Person extends StatelessWidget {
  const _Person({required this.me, required this.name, required this.onTap});

  final bool me;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Tap(
      onTap: onTap,
      radius: 20,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                PersonAvatar(me: me, size: 76),
                Positioned(
                  right: -4,
                  bottom: -2,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: d.bg2,
                      shape: BoxShape.circle,
                      border: Border.all(color: d.line),
                    ),
                    child: Icon(Icons.edit_rounded, size: 14, color: d.primary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: context.tt.titleMedium,
            ),
          ],
        ),
      ),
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
    final target = widget.me ? store.profile : store.partnerProfile;
    final hasPhoto = (target?.s('photo') ?? '').isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: PersonAvatar(me: widget.me, size: 96)),
        if (_ownsPhoto) ...[
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SoftButton(
                label: hasPhoto ? 'Change photo' : 'Add photo',
                icon: Icons.photo_camera_rounded,
                onPressed: _busy ? null : _photo,
              ),
              if (hasPhoto) ...[
                const SizedBox(width: 8),
                SoftButton(label: 'Remove', ghost: true, onPressed: _removePhoto),
              ],
            ],
          ),
        ],
        const SizedBox(height: 18),
        if (widget.me || !store.paired)
          AppField(
            controller: _name,
            label: 'Name',
            icon: Icons.person_rounded,
            capitalization: TextCapitalization.words,
            action: widget.me ? TextInputAction.done : TextInputAction.next,
            onSubmitted: widget.me ? (_) => _save() : null,
          ),
        if (!widget.me) ...[
          if (!store.paired) const SizedBox(height: 12),
          AppField(
            controller: _nick,
            label: 'What you call them',
            hint: store.partnerProfile?.s('name'),
            icon: Icons.favorite_rounded,
            capitalization: TextCapitalization.words,
            action: TextInputAction.done,
            onSubmitted: (_) => _save(),
          ),
        ],
        FormActions(onSave: _save),
      ],
    );
  }
}

class _PairCard extends StatelessWidget {
  const _PairCard({required this.cloud});

  final Cloud cloud;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final code = cloud.joinCode ?? '';
    return Glass(
      gradient: d.wash,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Your code', textAlign: TextAlign.center, style: context.tt.labelMedium?.copyWith(color: d.muted)),
          const SizedBox(height: 6),
          Tap(
            onTap: code.isEmpty
                ? null
                : () {
                    Clipboard.setData(ClipboardData(text: code));
                    toast(context, 'Code copied');
                  },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                code.isEmpty
                    ? const Shimmer(width: 150, height: 34)
                    : SelectableText(
                        code,
                        style: Fonts.display(size: 44, color: d.ink).copyWith(letterSpacing: 6),
                      ),
                if (code.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Icon(Icons.copy_rounded, size: 18, color: d.muted),
                ],
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Share it with your partner, or enter theirs',
            textAlign: TextAlign.center,
            style: context.tt.bodySmall,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  label: 'Enter a code',
                  icon: Icons.link_rounded,
                  height: 48,
                  onPressed: () =>
                      showSheet<void>(context, title: 'Connect with your partner', builder: (_) => const _JoinForm()),
                ),
              ),
              const SizedBox(width: 10),
              IconBtn(
                icon: Icons.autorenew_rounded,
                tooltip: 'New code',
                size: 48,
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
      AppField(
        controller: _code,
        label: 'Partner\'s code',
        icon: Icons.vpn_key_rounded,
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
            AppField(
              controller: _current,
              label: 'Current password',
              icon: Icons.lock_outline_rounded,
              obscure: true,
              capitalization: TextCapitalization.none,
              action: TextInputAction.next,
              autofill: const [AutofillHints.password],
            ),
            const SizedBox(height: 12),
          ],
          AppField(
            controller: _next,
            label: 'New password',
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
