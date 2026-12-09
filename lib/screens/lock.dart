import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../services/account.dart';
import '../ui/anim.dart';
import '../ui/brand.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import '../ui/art.dart';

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

  Widget _digit(String digit) {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Semantics(
        button: true,
        label: digit,
        excludeSemantics: true,
        child: Pressable(
          onTap: () => _press(digit),
          radius: 99,
          child: Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.surface,
              shape: BoxShape.circle,
              border: Border.all(color: c.line),
            ),
            child: Text(digit, style: context.tt.headlineSmall?.copyWith(fontSize: 26)),
          ),
        ),
      ),
    );
  }

  Widget _delete() {
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Semantics(
        button: true,
        label: 'Delete last digit',
        excludeSemantics: true,
        child: Pressable(
          onTap: _back,
          radius: 99,
          child: SizedBox(width: 72, height: 72, child: Icon(Icons.backspace_outlined, color: _code.isEmpty ? c.faint : c.muted, size: 24)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.title, textAlign: TextAlign.center, style: context.tt.titleLarge?.copyWith(fontSize: 21)),
        if (widget.subtitle != null) ...[
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(
              widget.subtitle!,
              textAlign: TextAlign.center,
              style: context.tt.bodyMedium?.copyWith(color: c.muted),
            ),
          ),
        ],
        const SizedBox(height: 26),
        Semantics(
          liveRegion: true,
          label: '${_code.length} of 4 digits entered',
          excludeSemantics: true,
          child: Shake(
            trigger: _shake,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 4; i++)
                  AnimatedContainer(
                    duration: Motion.fast,
                    margin: const EdgeInsets.symmetric(horizontal: 9),
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _code.length ? c.accent : Colors.transparent,
                      border: Border.all(color: i < _code.length ? c.accent : c.faint, width: 2),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(mainAxisSize: MainAxisSize.min, children: [for (final k in row) _digit(k)]),
        Row(mainAxisSize: MainAxisSize.min, children: [const SizedBox(width: 88, height: 88), _digit('0'), _delete()]),
      ],
    );
  }
}

class LockScreen extends StatelessWidget {
  const LockScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final c = context.c;
    return Backdrop(
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Logo(size: 56, animated: true),
                  const SizedBox(height: 20),
                  Keypad(
                    title: 'Enter your passcode',
                    subtitle: 'Ourly is locked. Type your 4-digit passcode to open it.',
                    onComplete: (code) {
                      if (!store.checkPasscode(code)) return false;
                      store.unlock();
                      return true;
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 44,
                    child: QuietButton(label: 'Sign out instead', color: c.muted, onPressed: () => context.read<Account>().signOut()),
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
  bool _mismatch = false;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final create = widget.create;
    final String title;
    final String subtitle;
    if (!create) {
      title = widget.title ?? 'Enter your passcode';
      subtitle = 'Type your 4-digit passcode to continue.';
    } else if (_first == null) {
      title = 'Choose a passcode';
      subtitle = _mismatch ? 'The two did not match. Pick 4 digits again.' : 'Pick 4 digits you will remember. Only you know it.';
    } else {
      title = 'Enter it again';
      subtitle = 'Type the same 4 digits to make sure.';
    }
    return AppPage(
      title: 'Passcode',
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconSquare(create ? Icons.password_rounded : Icons.lock_outline_rounded, size: 56),
              const SizedBox(height: 20),
              Keypad(
                key: ValueKey(_first),
                title: title,
                subtitle: subtitle,
                onComplete: (code) {
                  if (!create) {
                    if (!store.checkPasscode(code)) return false;
                    Navigator.of(context).pop(true);
                    return true;
                  }
                  if (_first == null) {
                    setState(() {
                      _first = code;
                      _mismatch = false;
                    });
                    return true;
                  }
                  if (_first != code) {
                    setState(() {
                      _first = null;
                      _mismatch = true;
                    });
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
  final ok = await Navigator.of(context).push<Object?>(MaterialPageRoute(builder: (_) => _PasscodePage(create: false, title: title)));
  return ok == true;
}

Future<String?> newPasscode(BuildContext context) async {
  final code = await Navigator.of(context).push<Object?>(MaterialPageRoute(builder: (_) => const _PasscodePage(create: true)));
  return code is String ? code : null;
}
