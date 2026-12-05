import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/account.dart';
import '../ui/glass.dart';
import '../ui/logo.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';

enum _Mode { signIn, signUp, forgot, code, reset }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  _Mode _mode = _Mode.signIn;
  bool _busy = false;
  bool _hidden = true;
  String? _error;
  String? _info;
  int _shake = 0;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  void _switch(_Mode mode) => setState(() {
    _mode = mode;
    _error = null;
    _info = null;
    _code.clear();
    if (mode == _Mode.reset) _password.clear();
  });

  Future<void> _run(Future<String?> Function() action, {void Function()? onOk}) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await action();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (result == Account.verify) {
        _mode = _Mode.code;
        _info = 'We sent a 6-digit code to ${_email.text.trim()}';
      } else if (result != null) {
        _error = result;
        _shake++;
      } else {
        onOk?.call();
      }
    });
  }

  void _submit() {
    final account = context.read<Account>();
    switch (_mode) {
      case _Mode.signIn:
        _run(() => account.signIn(_email.text, _password.text));
      case _Mode.signUp:
        _run(() => account.signUp(_name.text, _email.text, _password.text));
      case _Mode.code:
        _run(() => account.confirm(_email.text, _code.text));
      case _Mode.forgot:
        _run(
          () => account.sendReset(_email.text),
          onOk: () {
            _mode = _Mode.reset;
            _password.clear();
            _info = account.cloudMode ? 'We sent a 6-digit code to ${_email.text.trim()}' : null;
          },
        );
      case _Mode.reset:
        _run(() => account.finishReset(_email.text, _code.text, _password.text));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final account = context.read<Account>();
    final (title, action) = switch (_mode) {
      _Mode.signIn => ('Welcome back', 'Sign in'),
      _Mode.signUp => ('Create your account', 'Create account'),
      _Mode.forgot => ('Reset your password', account.cloudMode ? 'Send code' : 'Continue'),
      _Mode.code => ('Check your email', 'Confirm'),
      _Mode.reset => ('Choose a new password', 'Save and sign in'),
    };

    final passwordField = AppField(
      controller: _password,
      label: _mode == _Mode.reset ? 'New password' : 'Password',
      hint: _mode == _Mode.signIn ? null : 'At least 8 characters',
      icon: Icons.lock_rounded,
      obscure: _hidden,
      action: TextInputAction.done,
      onSubmitted: (_) => _submit(),
      autofill: [_mode == _Mode.signIn ? AutofillHints.password : AutofillHints.newPassword],
      suffix: IconButton(
        tooltip: _hidden ? 'Show password' : 'Hide password',
        icon: Icon(_hidden ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 20),
        onPressed: () => setState(() => _hidden = !_hidden),
      ),
    );

    final codeField = AppField(
      controller: _code,
      label: '6-digit code',
      icon: Icons.pin_rounded,
      keyboard: TextInputType.number,
      maxLength: 6,
      autofill: const [AutofillHints.oneTimeCode],
      action: _mode == _Mode.code ? TextInputAction.done : TextInputAction.next,
      onSubmitted: _mode == _Mode.code ? (_) => _submit() : null,
    );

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
                    const Entrance(scale: true, child: Logo(size: 76, animated: true)),
                    const SizedBox(height: 18),
                    Entrance(
                      index: 1,
                      child: Text(title, textAlign: TextAlign.center, style: Fonts.display(size: 40, color: d.ink)),
                    ),
                    const SizedBox(height: 22),
                    Entrance(
                      index: 2,
                      child: Shake(
                        trigger: _shake,
                        child: Glass(
                          blur: true,
                          radius: 30,
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                          child: AutofillGroup(
                            child: AnimatedSize(
                              duration: Motion.medium,
                              curve: Motion.curve,
                              alignment: Alignment.topCenter,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_info != null) ...[
                                    Text(_info!, style: context.tt.bodyMedium?.copyWith(color: d.muted)),
                                    const SizedBox(height: 14),
                                  ],
                                  if (_mode == _Mode.signUp) ...[
                                    AppField(
                                      controller: _name,
                                      label: 'Your name',
                                      icon: Icons.person_rounded,
                                      capitalization: TextCapitalization.words,
                                      action: TextInputAction.next,
                                      autofill: const [AutofillHints.givenName],
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  if (_mode != _Mode.code && _mode != _Mode.reset) ...[
                                    AppField(
                                      controller: _email,
                                      label: 'Email',
                                      icon: Icons.mail_rounded,
                                      keyboard: TextInputType.emailAddress,
                                      capitalization: TextCapitalization.none,
                                      action: _mode == _Mode.forgot ? TextInputAction.done : TextInputAction.next,
                                      onSubmitted: _mode == _Mode.forgot ? (_) => _submit() : null,
                                      autofill: const [AutofillHints.email],
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  if (_mode == _Mode.code || (_mode == _Mode.reset && account.cloudMode)) ...[
                                    codeField,
                                    const SizedBox(height: 14),
                                  ],
                                  if (_mode == _Mode.signIn || _mode == _Mode.signUp || _mode == _Mode.reset) ...[
                                    passwordField,
                                    const SizedBox(height: 6),
                                  ],
                                  if (_mode == _Mode.signIn)
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton(
                                        onPressed: () => _switch(_Mode.forgot),
                                        child: const Text('Forgot password?'),
                                      ),
                                    ),
                                  if (_error != null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4, bottom: 4),
                                      child: Row(
                                        children: [
                                          Icon(Icons.error_outline_rounded, size: 18, color: d.bad),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              _error!,
                                              style: context.tt.bodySmall?.copyWith(color: d.bad, fontSize: 13.5),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  const SizedBox(height: 12),
                                  PrimaryButton(label: action, onPressed: _submit, loading: _busy),
                                  if (_mode == _Mode.code)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: TextButton(
                                        onPressed: () => _run(
                                          () => account.resend(_email.text),
                                          onOk: () => _info = 'A new code is on its way',
                                        ),
                                        child: const Text('Send the code again'),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Entrance(
                      index: 3,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _mode == _Mode.signIn ? 'New here?' : 'Have an account?',
                            style: context.tt.bodyMedium?.copyWith(color: d.muted),
                          ),
                          TextButton(
                            onPressed: () => _switch(_mode == _Mode.signIn ? _Mode.signUp : _Mode.signIn),
                            child: Text(_mode == _Mode.signIn ? 'Create an account' : 'Sign in'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Entrance(
                      index: 4,
                      child: SoftButton(
                        label: 'Try the demo',
                        icon: Icons.play_arrow_rounded,
                        ghost: true,
                        onPressed: _busy ? null : () => account.startDemo(),
                      ),
                    ),
                    if (!account.cloudMode) ...[
                      const SizedBox(height: 16),
                      Entrance(
                        index: 5,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.phone_iphone_rounded, size: 15, color: d.faint),
                            const SizedBox(width: 6),
                            Text('Saved on this device', style: context.tt.bodySmall?.copyWith(color: d.faint)),
                          ],
                        ),
                      ),
                    ],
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
