import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/account.dart';
import '../services/social.dart';
import '../ui/anim.dart';
import '../ui/brand.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import '../ui/art.dart';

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
  SocialProvider? _with;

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

  Future<void> _social(SocialProvider provider) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _with = provider;
      _error = null;
    });
    final result = await context.read<Account>().socialSignIn(provider);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _with = null;
      if (result != null && result != Account.cancelled) {
        _error = result;
        _shake++;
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
    final c = context.c;
    final account = context.read<Account>();
    final cloud = account.cloudMode;
    final apple = Social.available(SocialProvider.apple);
    final google = Social.available(SocialProvider.google);
    final dark = c.dark;
    final (title, explain, action) = switch (_mode) {
      _Mode.signIn => ('Welcome back', 'Use the email and password you signed up with.', 'Sign in'),
      _Mode.signUp => ('Create your account', 'It takes a minute. Then you set up your space.', 'Create account'),
      _Mode.forgot => (
        'Reset your password',
        cloud ? 'Enter your email and we will send you a 6-digit code.' : 'Enter the email of the account on this device.',
        cloud ? 'Send code' : 'Continue',
      ),
      _Mode.code => ('Check your email', 'Type the 6-digit code from the email to confirm your account.', 'Confirm email'),
      _Mode.reset => (
        'Choose a new password',
        cloud ? 'Type the code from the email, then a new password.' : 'Type a new password for this account.',
        'Save and sign in',
      ),
    };
    final social = (_mode == _Mode.signIn || _mode == _Mode.signUp) && (apple || google);

    final passwordField = InputField(
      controller: _password,
      label: _mode == _Mode.reset ? 'New password' : 'Password',
      help: _mode == _Mode.signIn ? null : 'At least 8 characters.',
      icon: Icons.lock_outline_rounded,
      obscure: _hidden,
      action: TextInputAction.done,
      onSubmitted: (_) => _submit(),
      capitalization: TextCapitalization.none,
      autofill: [_mode == _Mode.signIn ? AutofillHints.password : AutofillHints.newPassword],
      suffix: IconButton(
        tooltip: _hidden ? 'Show password' : 'Hide password',
        icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
        onPressed: () => setState(() => _hidden = !_hidden),
      ),
    );

    final codeField = InputField(
      controller: _code,
      label: '6-digit code',
      help: 'Check your inbox. It can take a minute, and sometimes lands in spam.',
      icon: Icons.pin_outlined,
      keyboard: TextInputType.number,
      maxLength: 6,
      capitalization: TextCapitalization.none,
      autofill: const [AutofillHints.oneTimeCode],
      action: _mode == _Mode.code ? TextInputAction.done : TextInputAction.next,
      onSubmitted: _mode == _Mode.code ? (_) => _submit() : null,
    );

    const gap = SizedBox(height: 16);

    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(pagePad, 28, pagePad, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: Logo(size: 60, animated: true)),
                    const SizedBox(height: 14),
                    const Center(child: Wordmark(size: 28)),
                    const SizedBox(height: 6),
                    Text(
                      cloud
                          ? 'An account keeps your space backed up and lets you sign in on any phone.'
                          : 'An account keeps your space private. Everything is saved on this device.',
                      textAlign: TextAlign.center,
                      style: context.tt.bodyMedium?.copyWith(color: c.muted),
                    ),
                    const SizedBox(height: 24),
                    Shake(
                      trigger: _shake,
                      child: Panel(
                        padding: const EdgeInsets.all(20),
                        child: AutofillGroup(
                          child: AnimatedSize(
                            duration: Motion.medium,
                            curve: Motion.curve,
                            alignment: Alignment.topCenter,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(title, style: context.tt.titleLarge),
                                const SizedBox(height: 2),
                                Text(explain, style: context.tt.bodySmall),
                                const SizedBox(height: 18),
                                if (_info != null) Callout(icon: Icons.mark_email_read_outlined, title: _info!),
                                if (_mode == _Mode.signUp) ...[
                                  InputField(
                                    controller: _name,
                                    label: 'Your name',
                                    help: 'Shown in the app. You can change it later.',
                                    icon: Icons.person_outline_rounded,
                                    capitalization: TextCapitalization.words,
                                    action: TextInputAction.next,
                                    autofill: const [AutofillHints.givenName],
                                  ),
                                  gap,
                                ],
                                if (_mode != _Mode.code && _mode != _Mode.reset) ...[
                                  InputField(
                                    controller: _email,
                                    label: 'Email',
                                    icon: Icons.mail_outline_rounded,
                                    keyboard: TextInputType.emailAddress,
                                    capitalization: TextCapitalization.none,
                                    action: _mode == _Mode.forgot ? TextInputAction.done : TextInputAction.next,
                                    onSubmitted: _mode == _Mode.forgot ? (_) => _submit() : null,
                                    autofill: const [AutofillHints.email],
                                  ),
                                  if (_mode != _Mode.forgot) gap,
                                ],
                                if (_mode == _Mode.code || (_mode == _Mode.reset && cloud)) ...[codeField, if (_mode == _Mode.reset) gap],
                                if (_mode == _Mode.signIn || _mode == _Mode.signUp || _mode == _Mode.reset) passwordField,
                                if (_mode == _Mode.signIn)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: SizedBox(
                                        height: 44,
                                        child: QuietButton(label: 'Forgot password?', onPressed: () => _switch(_Mode.forgot)),
                                      ),
                                    ),
                                  )
                                else
                                  const SizedBox(height: 16),
                                if (_error != null) ...[
                                  const SizedBox(height: 4),
                                  Callout(icon: Icons.error_outline_rounded, title: _error!, color: c.bad),
                                ] else if (_mode == _Mode.signIn)
                                  const SizedBox(height: 8),
                                PrimaryButton(label: action, onPressed: _submit, loading: _busy && _with == null),
                                if (_mode == _Mode.code)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Center(
                                      child: SizedBox(
                                        height: 44,
                                        child: QuietButton(
                                          label: 'Send the code again',
                                          onPressed: () => _run(() => account.resend(_email.text), onOk: () => _info = 'A new code is on its way'),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (social) ...[
                                  const SizedBox(height: 18),
                                  Row(
                                    children: [
                                      Expanded(child: Divider(height: 1, color: c.line)),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12),
                                        child: Text('or', style: context.tt.bodySmall),
                                      ),
                                      Expanded(child: Divider(height: 1, color: c.line)),
                                    ],
                                  ),
                                  const SizedBox(height: 18),
                                  if (apple)
                                    _SocialButton(
                                      label: 'Continue with Apple',
                                      mark: Icon(Icons.apple, size: 22, color: dark ? Colors.black : Colors.white),
                                      background: dark ? Colors.white : Colors.black,
                                      foreground: dark ? Colors.black : Colors.white,
                                      loading: _with == SocialProvider.apple,
                                      onPressed: _busy ? null : () => _social(SocialProvider.apple),
                                    ),
                                  if (apple && google) const SizedBox(height: 10),
                                  if (google)
                                    _SocialButton(
                                      label: 'Continue with Google',
                                      mark: const SizedBox.square(dimension: 20, child: CustomPaint(painter: _GoogleMark())),
                                      background: dark ? const Color(0xFF131314) : Colors.white,
                                      foreground: dark ? const Color(0xFFE3E3E3) : const Color(0xFF1F1F1F),
                                      border: dark ? const Color(0xFF8E918F) : const Color(0xFF747775),
                                      loading: _with == SocialProvider.google,
                                      onPressed: _busy ? null : () => _social(SocialProvider.google),
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_mode == _Mode.signIn || _mode == _Mode.signUp)
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(_mode == _Mode.signIn ? 'New here?' : 'Have an account?', style: context.tt.bodyMedium?.copyWith(color: c.muted)),
                          SizedBox(
                            height: 44,
                            child: QuietButton(
                              label: _mode == _Mode.signIn ? 'Create an account' : 'Sign in',
                              onPressed: () => _switch(_mode == _Mode.signIn ? _Mode.signUp : _Mode.signIn),
                            ),
                          ),
                        ],
                      )
                    else
                      Center(
                        child: SizedBox(
                          height: 44,
                          child: QuietButton(label: 'Back to sign in', icon: Icons.arrow_back_rounded, onPressed: () => _switch(_Mode.signIn)),
                        ),
                      ),
                    const SizedBox(height: 18),
                    SecondaryButton(label: 'Try the demo', icon: Icons.play_arrow_rounded, onPressed: _busy ? null : () => account.startDemo()),
                    const SizedBox(height: 8),
                    Text(
                      'Look around with sample data first. It is cleared when you leave the demo.',
                      textAlign: TextAlign.center,
                      style: context.tt.bodySmall,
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

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.label,
    required this.mark,
    required this.background,
    required this.foreground,
    this.border,
    this.loading = false,
    this.onPressed,
  });

  final String label;
  final Widget mark;
  final Color background;
  final Color foreground;
  final Color? border;
  final bool loading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onPressed != null && !loading,
    label: label,
    excludeSemantics: true,
    child: AnimatedOpacity(
      opacity: onPressed == null && !loading ? 0.5 : 1,
      duration: Motion.fast,
      child: Pressable(
        onTap: loading ? null : onPressed,
        radius: 14,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(14),
            border: border == null ? null : Border.all(color: border!),
          ),
          child: Center(
            child: loading
                ? Loader(color: foreground)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      mark,
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tt.labelLarge?.copyWith(color: foreground),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
}

class _GoogleMark extends CustomPainter {
  const _GoogleMark();

  static const _blue = Color(0xFF4285F4);
  static const _green = Color(0xFF34A853);
  static const _yellow = Color(0xFFFBBC05);
  static const _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.2;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    double rad(double deg) => deg * 3.141592653589793 / 180;
    Paint pen(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, rad(0), rad(45), false, pen(_blue));
    canvas.drawArc(rect, rad(45), rad(97), false, pen(_green));
    canvas.drawArc(rect, rad(142), rad(76), false, pen(_yellow));
    canvas.drawArc(rect, rad(218), rad(102), false, pen(_red));
    canvas.drawRect(Rect.fromLTWH(size.width / 2, size.height / 2 - stroke / 2, size.width / 2, stroke), Paint()..color = _blue);
  }

  @override
  bool shouldRepaint(_GoogleMark oldDelegate) => false;
}
