import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../data/store.dart';
import '../services/account.dart';
import '../services/cloud.dart';
import '../services/notifications.dart';
import '../ui/glass.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late final TextEditingController _name;
  late final TextEditingController _partner;
  final _code = TextEditingController();
  DateTime? _since;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final store = context.read<Store>();
    _name = TextEditingController(text: store.myName);
    _partner = TextEditingController(text: store.partnerProfile?.s('name') ?? '');
    _since = store.since;
  }

  @override
  void dispose() {
    _name.dispose();
    _partner.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final store = context.read<Store>();
    final cloud = context.read<Cloud>();
    final notifications = context.read<Notifications>();
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Enter your name');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    store.update(store.profile, {'name': _name.text.trim()});
    final code = _code.text.trim();
    if (code.isNotEmpty && Cloud.on) {
      final problem = await cloud.join(code);
      if (!mounted) return;
      if (problem != null) {
        setState(() {
          _busy = false;
          _error = problem;
        });
        return;
      }
    }
    if (_partner.text.trim().isNotEmpty) {
      if (store.paired) {
        store.update(store.profile, {'nick': _partner.text.trim()});
      } else {
        store.update(store.ensurePartnerProfile(), {'name': _partner.text.trim()});
      }
    }
    if (_since != null) store.since = _since;
    notifications.requestPermission();
    store.setAccount('setup', true);
  }

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Entrance(
                      scale: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Avatar(name: '', size: 64),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Beat(child: Icon(Icons.favorite_rounded, size: 30, color: d.primary)),
                          ),
                          const Avatar(name: '', size: 64, alt: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Entrance(
                      index: 1,
                      child: Text('The two of you', style: Fonts.display(size: 40, color: d.ink)),
                    ),
                    const SizedBox(height: 22),
                    Entrance(
                      index: 2,
                      child: Glass(
                        blur: true,
                        radius: 30,
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppField(
                              controller: _name,
                              label: 'Your name',
                              icon: Icons.person_rounded,
                              capitalization: TextCapitalization.words,
                              action: TextInputAction.next,
                            ),
                            const SizedBox(height: 14),
                            AppField(
                              controller: _partner,
                              label: 'Their name',
                              icon: Icons.favorite_rounded,
                              capitalization: TextCapitalization.words,
                              action: TextInputAction.done,
                            ),
                            const SizedBox(height: 14),
                            PickerTile(
                              icon: Icons.event_rounded,
                              label: 'Together since',
                              value: _since == null ? 'Choose a date' : longDate(_since!),
                              onTap: () async {
                                final picked = await pickDate(context, initial: _since, last: DateTime.now());
                                if (picked != null) setState(() => _since = picked);
                              },
                            ),
                            if (Cloud.on && !context.read<Store>().isDemo) ...[
                              const SizedBox(height: 14),
                              AppField(
                                controller: _code,
                                label: 'Partner code (optional)',
                                hint: 'ABC123',
                                icon: Icons.link_rounded,
                                capitalization: TextCapitalization.characters,
                                maxLength: 6,
                              ),
                            ],
                            if (_error != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(_error!, style: context.tt.bodySmall?.copyWith(color: d.bad, fontSize: 13.5)),
                              ),
                            const SizedBox(height: 20),
                            PrimaryButton(label: 'Continue', onPressed: _finish, loading: _busy),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Entrance(
                      index: 3,
                      child: TextButton(
                        onPressed: () => context.read<Account>().signOut(),
                        child: const Text('Use another account'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
