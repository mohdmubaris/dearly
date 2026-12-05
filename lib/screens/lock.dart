import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../services/account.dart';
import '../ui/glass.dart';
import '../ui/logo.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';

class Keypad extends StatefulWidget {
  const Keypad({super.key, required this.title, required this.onComplete, this.subtitle});

  final String title;
  final String? subtitle;
  final bool Function(String code) onComplete;

  @override
  State<Keypad> createState() => _KeypadState();
}

class _KeypadState extends State<Keypad> {
  String _code = '';
  int _shake = 0;

  void _press(String digit) {
    if (_code.length >= 4) return;
    setState(() => _code += digit);
    if (_code.length == 4) {
      final entered = _code;
      Future.delayed(const Duration(milliseconds: 140), () {
        if (!mounted) return;
        final ok = widget.onComplete(entered);
        if (!mounted) return;
        setState(() {
          _code = '';
          if (!ok) {
            _shake++;
            Haptic.heavy();
          }
        });
      });
    }
  }

  void _back() {
    if (_code.isEmpty) return;
    setState(() => _code = _code.substring(0, _code.length - 1));
  }

  Widget _key(String label, {IconData? icon, VoidCallback? onTap}) {
    final d = context.d;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Tap(
        onTap: onTap ?? () => _press(label),
        radius: 99,
        scale: 0.9,
        child: Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: icon == null
              ? BoxDecoration(color: d.glass, shape: BoxShape.circle, border: Border.all(color: d.stroke))
              : null,
          child: icon == null
              ? Text(label, style: context.tt.headlineSmall?.copyWith(fontSize: 26, fontWeight: FontWeight.w700))
              : Icon(icon, color: d.muted, size: 26),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.title, textAlign: TextAlign.center, style: context.tt.headlineSmall),
        if (widget.subtitle != null) ...[
          const SizedBox(height: 6),
          Text(widget.subtitle!, textAlign: TextAlign.center, style: context.tt.bodyMedium?.copyWith(color: d.muted)),
        ],
        const SizedBox(height: 24),
        Shake(
          trigger: _shake,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 4; i++)
                AnimatedContainer(
                  duration: Motion.fast,
                  margin: const EdgeInsets.symmetric(horizontal: 9),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _code.length ? d.primary : Colors.transparent,
                    border: Border.all(color: i < _code.length ? d.primary : d.faint, width: 2),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(mainAxisSize: MainAxisSize.min, children: [for (final k in row) _key(k)]),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 88, height: 88),
            _key('0'),
            _key('', icon: Icons.backspace_outlined, onTap: _back),
          ],
        ),
      ],
    );
  }
}

class LockScreen extends StatelessWidget {
  const LockScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    return Material(
      color: context.d.bg,
      child: AppBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Logo(size: 64, animated: true),
                  const SizedBox(height: 22),
                  Keypad(
                    title: 'Enter your passcode',
                    onComplete: (code) {
                      if (!store.checkPasscode(code)) return false;
                      store.unlock();
                      return true;
                    },
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => context.read<Account>().signOut(),
                    child: const Text('Sign out instead'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PasscodePage extends StatefulWidget {
  const _PasscodePage({required this.create, this.title});

  final bool create;
  final String? title;

  @override
  State<_PasscodePage> createState() => _PasscodePageState();
}

class _PasscodePageState extends State<_PasscodePage> {
  String? _first;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    return Screen(
      title: '',
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconBubble(widget.create ? Icons.password_rounded : Icons.lock_rounded, size: 64),
              const SizedBox(height: 20),
              Keypad(
                key: ValueKey(_first),
                title: widget.create
                    ? (_first == null ? 'Choose a passcode' : 'Enter it again')
                    : (widget.title ?? 'Enter your passcode'),
                subtitle: widget.create ? '4 digits' : null,
                onComplete: (code) {
                  if (!widget.create) {
                    if (!store.checkPasscode(code)) return false;
                    Navigator.of(context).pop(true);
                    return true;
                  }
                  if (_first == null) {
                    setState(() => _first = code);
                    return true;
                  }
                  if (_first != code) {
                    setState(() => _first = null);
                    return false;
                  }
                  Navigator.of(context).pop(code);
                  return true;
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool> askPasscode(BuildContext context, {String? title}) async {
  final ok = await Navigator.of(
    context,
  ).push<Object?>(MaterialPageRoute(builder: (_) => _PasscodePage(create: false, title: title)));
  return ok == true;
}

Future<String?> newPasscode(BuildContext context) async {
  final code = await Navigator.of(
    context,
  ).push<Object?>(MaterialPageRoute(builder: (_) => const _PasscodePage(create: true)));
  return code is String ? code : null;
}
