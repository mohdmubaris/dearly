import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../data/store.dart';
import '../services/account.dart';
import '../services/cloud.dart';
import '../services/notifications.dart';
import '../ui/brand.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import '../ui/art.dart';
import 'notify.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  static const _nameMissing = 'Enter your name';

  late final TextEditingController _name;
  late final TextEditingController _partner;
  final _code = TextEditingController();
  DateTime? _since;
  bool _busy = false;
  bool _asking = false;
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
    if (_name.text.trim().isEmpty) {
      setState(() => _error = _nameMissing);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    store.update(store.profile, {'name': _name.text.trim()});
    store.adoptUsage();
    final code = store.solo ? '' : _code.text.trim();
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
    if (context.read<Notifications>().supported) {
      setState(() {
        _busy = false;
        _asking = true;
      });
      return;
    }
    store.setAccount('setup', true);
  }

  Future<void> _allow() async {
    final store = context.read<Store>();
    final notifications = context.read<Notifications>();
    setState(() => _busy = true);
    await notifications.requestPermission();
    store.setAccount('setup', true);
  }

  void _later() => context.read<Store>().setAccount('setup', true);

  Future<void> _pickSince() async {
    final picked = await pickDate(context, initial: _since, last: DateTime.now());
    if (picked != null) setState(() => _since = picked);
  }

  @override
  Widget build(BuildContext context) {
    if (_asking) return NotifyAsk(onAllow: _allow, onLater: _later, busy: _busy);
    final c = context.c;
    final solo = context.select<Store, bool>((s) => s.solo);
    final pairing = Cloud.on && !context.read<Store>().isDemo && context.feature('pairing');
    final nameError = _error == _nameMissing ? _error : null;
    final otherError = _error != null && _error != _nameMissing ? _error : null;
    const gap = SizedBox(height: 20);

    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(pagePad, 28, pagePad, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: Logo(size: 56)),
                    const SizedBox(height: 16),
                    Text('The two of you', textAlign: TextAlign.center, style: context.tt.headlineMedium),
                    const SizedBox(height: 6),
                    Text(
                      'A few details to set up your space. You can change them any time in Settings.',
                      textAlign: TextAlign.center,
                      style: context.tt.bodyMedium?.copyWith(color: c.muted),
                    ),
                    const SizedBox(height: 22),
                    if (solo) const Callout(icon: Icons.visibility_off_outlined, title: 'Just me', body: 'Private to you. They never get an invite.'),
                    Panel(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InputField(
                            controller: _name,
                            label: 'Your name',
                            help: solo ? 'We use it to greet you.' : 'Your partner sees this name.',
                            icon: Icons.person_outline_rounded,
                            capitalization: TextCapitalization.words,
                            action: TextInputAction.next,
                            autofill: const [AutofillHints.givenName],
                            error: nameError,
                            onChanged: nameError == null ? null : (_) => setState(() => _error = null),
                          ),
                          gap,
                          InputField(
                            controller: _partner,
                            label: 'Their name',
                            help: solo ? 'The person this space is about. Only you see it.' : 'The name you use for them in Ourly.',
                            icon: Icons.favorite_border_rounded,
                            capitalization: TextCapitalization.words,
                            action: TextInputAction.done,
                          ),
                          gap,
                          PickRow(
                            icon: Icons.event_outlined,
                            label: 'Together since',
                            value: _since == null ? 'Choose a date' : longDate(_since!),
                            onTap: _pickSince,
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 2, top: 6),
                            child: Text('We count your days together from this date. You can add it later.', style: context.tt.bodySmall),
                          ),
                          if (pairing) ...[
                            gap,
                            InputField(
                              controller: _code,
                              label: 'Partner code (optional)',
                              hint: 'ABC123',
                              help:
                                  'Has your partner already joined? Type the code from their Settings to connect. '
                                  'You can also do this later.',
                              icon: Icons.link_rounded,
                              capitalization: TextCapitalization.characters,
                              maxLength: 6,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (otherError != null) ...[
                      const SizedBox(height: 14),
                      Callout(icon: Icons.error_outline_rounded, title: otherError, color: c.bad),
                    ] else
                      const SizedBox(height: 20),
                    PrimaryButton(dark: true, label: 'Save and continue', onPressed: _finish, loading: _busy),
                    const SizedBox(height: 8),
                    Center(
                      child: SizedBox(
                        height: 44,
                        child: QuietButton(label: 'Use another account', color: c.muted, onPressed: () => context.read<Account>().signOut()),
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
