import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app.dart';
import '../core/config.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../data/chat.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../services/touch.dart';
import '../ui/anim.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import 'chat.dart';

class TouchGlyph extends StatefulWidget {
  const TouchGlyph({super.key, required this.pattern, this.trigger = 0, this.size = 52, this.loop = false, this.inverse = false});

  final TouchPattern pattern;
  final int trigger;
  final double size;
  final bool loop;
  final bool inverse;

  @override
  State<TouchGlyph> createState() => _TouchGlyphState();
}

class _TouchGlyphState extends State<TouchGlyph> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: _total);

  Duration get _total => Duration(milliseconds: widget.pattern.length + (widget.loop ? 1100 : 260));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.loop && !Motion.off(context) && !_c.isAnimating) _c.repeat();
  }

  @override
  void didUpdateWidget(TouchGlyph old) {
    super.didUpdateWidget(old);
    if (old.pattern.id != widget.pattern.id) _c.duration = _total;
    if (old.trigger != widget.trigger && !Motion.off(context)) {
      _c.duration = _total;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final size = widget.size;
    return SizedBox.square(
      dimension: size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final ms = _c.value * _total.inMilliseconds;
          final active = _c.isAnimating;
          final k = active ? widget.pattern.intensity(ms) : 0.0;
          final turn = widget.pattern.wiggle ? math.sin(ms / 26) * 0.2 * k : 0.0;
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: 1 + 0.55 * k,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: (widget.inverse ? Colors.white : c.accent).withValues(alpha: 0.6 * k), width: 2),
                  ),
                ),
              ),
              Transform.rotate(
                angle: turn,
                child: Transform.scale(
                  scale: 1 + 0.2 * k,
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: widget.inverse ? null : c.gradient,
                      color: widget.inverse ? Colors.white : null,
                      boxShadow: [
                        BoxShadow(
                          color: (widget.inverse ? Colors.black : c.accent).withValues(alpha: (widget.inverse ? 0.1 : 0.28) + 0.3 * k),
                          blurRadius: size * (0.3 + 0.3 * k),
                          offset: Offset(0, size * 0.1),
                        ),
                      ],
                    ),
                    child: Icon(widget.pattern.icon, color: widget.inverse ? c.accent : Colors.white, size: size * 0.48),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

Future<void> showTouchSheet(BuildContext context) {
  final store = context.read<Store>();
  return showSheet<void>(
    context,
    title: 'Send a touch',
    subtitle: 'Tap a card to feel it first. ${store.partnerFirst} feels it on their phone.',
    builder: (sheet) => _TouchSheet(host: context),
  );
}

class _TouchSheet extends StatefulWidget {
  const _TouchSheet({required this.host});

  final BuildContext host;

  @override
  State<_TouchSheet> createState() => _TouchSheetState();
}

class _TouchSheetState extends State<_TouchSheet> {
  final Map<String, int> _plays = {};
  String? _sent;

  void _preview(TouchPattern p) {
    setState(() => _plays[p.id] = (_plays[p.id] ?? 0) + 1);
    playTouch(p.id);
  }

  Future<void> _send(TouchPattern p) async {
    final store = context.read<Store>();
    final name = store.partnerFirst;
    if (!store.canTouch) {
      toast(widget.host, 'Pair with $name first to send touches.');
      return;
    }
    if (_sent != null) return;
    Haptic.success();
    store.sendTouch(p.id);
    setState(() {
      _sent = p.id;
      _plays[p.id] = (_plays[p.id] ?? 0) + 1;
    });
    await Future<void>.delayed(const Duration(milliseconds: 750));
    if (!mounted) return;
    Navigator.of(context).pop();
    if (widget.host.mounted) toast(widget.host, 'Sent. $name will feel it.');
  }

  void _pad() {
    Navigator.of(context).pop();
    if (widget.host.mounted) open(widget.host, const TouchPadScreen());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, p) in touchPatterns.indexed)
          FadeIn(
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                onTap: () => _preview(p),
                child: Row(
                  children: [
                    TouchGlyph(pattern: p, trigger: _plays[p.id] ?? 0, size: 50),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.label, style: context.tt.titleSmall?.copyWith(fontSize: 15)),
                          const SizedBox(height: 2),
                          Text(p.description, style: context.tt.bodySmall),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _SendChip(sent: _sent == p.id, onTap: () => _send(p)),
                  ],
                ),
              ),
            ),
          ),
        FadeIn(
          index: touchPatterns.length,
          child: Pressable(
            onTap: _pad,
            radius: 24,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
              decoration: BoxDecoration(
                gradient: c.wash,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: c.accent.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  Looping(
                    duration: const Duration(milliseconds: 2200),
                    builder: (context, t, child) => Transform.scale(scale: 1 + 0.06 * math.sin(t * 2 * math.pi), child: child),
                    child: const Orb(size: 50, child: Icon(Icons.fingerprint_rounded, color: Colors.white, size: 26)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Hold to touch', style: context.tt.titleSmall?.copyWith(fontSize: 15)),
                        const SizedBox(height: 2),
                        Text('Feel each other through the screen, live.', style: context.tt.bodySmall),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.faint),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SendChip extends StatelessWidget {
  const _SendChip({required this.sent, required this.onTap});

  final bool sent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      label: sent ? 'Sent' : 'Send',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        radius: 99,
        child: AnimatedContainer(
          duration: Motion.medium,
          curve: Motion.curve,
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            gradient: sent ? null : c.gradient,
            color: sent ? c.ok : null,
            borderRadius: BorderRadius.circular(99),
            boxShadow: [BoxShadow(color: (sent ? c.ok : c.accent).withValues(alpha: 0.28), blurRadius: 12, offset: const Offset(0, 4))],
          ),
          alignment: Alignment.center,
          child: AnimatedSwitcher(
            duration: Motion.medium,
            transitionBuilder: (child, a) => ScaleTransition(
              scale: a,
              child: FadeTransition(opacity: a, child: child),
            ),
            child: Row(
              key: ValueKey(sent),
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(sent ? Icons.check_rounded : Icons.send_rounded, size: 16, color: Colors.white),
                const SizedBox(width: 6),
                Text(
                  sent ? 'Sent' : 'Send',
                  style: context.tt.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Ripple {
  _Ripple(this.at, this.mine) : born = DateTime.now();

  final Offset at;
  final bool mine;
  final DateTime born;
}

class TouchPadScreen extends StatefulWidget {
  const TouchPadScreen({super.key});

  @override
  State<TouchPadScreen> createState() => _TouchPadScreenState();
}

class _TouchPadScreenState extends State<TouchPadScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _tick = AnimationController(vsync: this, duration: const Duration(seconds: 4));
  final _ripples = <_Ripple>[];
  final _beat = TouchHeartbeat();
  final _rnd = math.Random();
  final _padKey = GlobalKey();

  Offset? _mine;
  Offset? _theirs;
  bool _joined = false;
  RealtimeChannel? _channel;
  Timer? _hello;
  Timer? _rippleTimer;
  Timer? _status;
  Timer? _demo;
  Timer? _demoMove;
  DateTime? _partnerSeen;
  DateTime _lastRemote = DateTime(2000);
  DateTime _lastSent = DateTime(2000);
  bool _live = false;
  String _me = '';

  @override
  void initState() {
    super.initState();
    _tick.repeat();
    final store = context.read<Store>();
    _me = store.me;
    final couple = context.read<Cloud>().coupleId;
    if (AppConfig.cloud && couple != null && store.paired) {
      _connect(couple);
    } else if (store.isDemo) {
      _startDemo();
    }
    _status = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final stale = DateTime.now().difference(_lastRemote).inMilliseconds > 2600;
      if (_channel != null && _theirs != null && stale) {
        _setTheirs(null);
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    if (_mine != null) _send('touch', {'state': 'end'});
    _tick.dispose();
    _beat.stop();
    _hello?.cancel();
    _rippleTimer?.cancel();
    _status?.cancel();
    _demo?.cancel();
    _demoMove?.cancel();
    final channel = _channel;
    if (channel != null) {
      _channel = null;
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    super.dispose();
  }

  void _connect(String couple) {
    try {
      final client = Supabase.instance.client;
      _channel = client.channel('dearly-touch-$couple', opts: const RealtimeChannelConfig(self: false))
        ..onBroadcast(event: 'touch', callback: _onRemote)
        ..onBroadcast(event: 'hello', callback: _onHello)
        ..subscribe((status, _) {
          if (status == RealtimeSubscribeStatus.subscribed) {
            _live = true;
            _send('hello', const {});
          } else if (status == RealtimeSubscribeStatus.channelError || status == RealtimeSubscribeStatus.closed) {
            _live = false;
          }
          if (mounted) setState(() {});
        });
      _hello = Timer.periodic(const Duration(seconds: 4), (_) => _send('hello', const {}));
    } catch (_) {
      _channel = null;
    }
  }

  Future<void> _send(String event, Map<String, dynamic> payload) async {
    final channel = _channel;
    if (channel == null) return;
    try {
      await channel.sendBroadcastMessage(event: event, payload: {...payload, 'from': _me});
    } catch (_) {}
  }

  Map<String, dynamic> _body(Map<String, dynamic> msg) {
    final inner = msg['payload'];
    return inner is Map ? Map<String, dynamic>.from(inner) : msg;
  }

  void _onHello(Map<String, dynamic> msg) {
    final body = _body(msg);
    if (body['from'] == _me) return;
    _partnerSeen = DateTime.now();
    if (mounted) setState(() {});
  }

  void _onRemote(Map<String, dynamic> msg) {
    final body = _body(msg);
    if (body['from'] == _me || !mounted) return;
    _partnerSeen = DateTime.now();
    _lastRemote = DateTime.now();
    final state = body['state'];
    if (state == 'end') {
      _setTheirs(null);
      return;
    }
    final x = body['x'];
    final y = body['y'];
    if (x is! num || y is! num) return;
    final point = Offset(x.toDouble().clamp(0, 1), y.toDouble().clamp(0, 1));
    if (state == 'start' || _theirs == null) _ripples.add(_Ripple(point, false));
    _setTheirs(point);
  }

  void _setTheirs(Offset? point) {
    if (!mounted) return;
    setState(() => _theirs = point);
    _sync();
  }

  bool get _partnerHere {
    if (context.read<Store>().isDemo) return true;
    final seen = _partnerSeen;
    return seen != null && DateTime.now().difference(seen).inSeconds < 10;
  }

  void _sync() {
    final anyone = _mine != null || _theirs != null;
    if (anyone) {
      _beat.start();
      _rippleTimer ??= Timer.periodic(const Duration(milliseconds: 560), (_) {
        if (!mounted) return;
        final mine = _mine;
        final theirs = _theirs;
        if (mine != null) {
          _ripples.add(_Ripple(mine, true));
          if (DateTime.now().difference(_lastSent).inMilliseconds > 500) {
            _lastSent = DateTime.now();
            _send('touch', {'state': 'move', 'x': mine.dx, 'y': mine.dy});
          }
        }
        if (theirs != null) _ripples.add(_Ripple(theirs, false));
        _ripples.removeWhere((r) => DateTime.now().difference(r.born).inMilliseconds > 1800);
      });
    } else {
      _beat.stop();
      _rippleTimer?.cancel();
      _rippleTimer = null;
    }
    final mine = _mine;
    final theirs = _theirs;
    final joined = mine != null && theirs != null && (mine - theirs).distance < 0.17;
    if (joined != _joined) {
      setState(() => _joined = joined);
      if (joined) {
        Haptic.heavy();
        final box = _padKey.currentContext?.findRenderObject();
        if (box is RenderBox && box.hasSize) {
          final mid = Offset((mine.dx + theirs.dx) / 2 * box.size.width, (mine.dy + theirs.dy) / 2 * box.size.height);
          Celebrate.hearts(context, origin: box.localToGlobal(mid), count: 10);
        }
      }
    }
  }

  Offset _norm(Offset local, Size size) => Offset((local.dx / size.width).clamp(0.0, 1.0), (local.dy / size.height).clamp(0.0, 1.0));

  void _down(Offset local, Size size) {
    final p = _norm(local, size);
    Haptic.light();
    setState(() => _mine = p);
    _ripples.add(_Ripple(p, true));
    _lastSent = DateTime.now();
    _send('touch', {'state': 'start', 'x': p.dx, 'y': p.dy});
    _sync();
  }

  void _move(Offset local, Size size) {
    if (_mine == null) return;
    final p = _norm(local, size);
    setState(() => _mine = p);
    final now = DateTime.now();
    if (now.difference(_lastSent).inMilliseconds >= 70) {
      _lastSent = now;
      _send('touch', {'state': 'move', 'x': p.dx, 'y': p.dy});
    }
    _sync();
  }

  void _up() {
    if (_mine == null) return;
    setState(() => _mine = null);
    _send('touch', {'state': 'end'});
    _sync();
  }

  void _startDemo() {
    _demo = Timer.periodic(const Duration(milliseconds: 3800), (_) {
      if (!mounted || _theirs != null) return;
      if (_mine == null && _rnd.nextDouble() < 0.45) return;
      _demoTouch();
    });
    Timer(const Duration(milliseconds: 1400), () {
      if (mounted && _theirs == null) _demoTouch();
    });
  }

  void _demoTouch() {
    final chase = _mine != null && _rnd.nextDouble() < 0.7;
    Offset rand() => Offset(0.2 + _rnd.nextDouble() * 0.6, 0.2 + _rnd.nextDouble() * 0.6);
    var target = rand();
    var at = chase ? rand() : target;
    final stop = DateTime.now().add(Duration(milliseconds: 2200 + _rnd.nextInt(1800)));
    _ripples.add(_Ripple(at, false));
    _setTheirs(at);
    _demoMove?.cancel();
    _demoMove = Timer.periodic(const Duration(milliseconds: 60), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (DateTime.now().isAfter(stop)) {
        timer.cancel();
        _setTheirs(null);
        return;
      }
      final mine = _mine;
      if (chase && mine != null) target = mine + const Offset(0.03, -0.02);
      final jitter = Offset((_rnd.nextDouble() - 0.5) * 0.01, (_rnd.nextDouble() - 0.5) * 0.01);
      at = Offset.lerp(at, target, chase ? 0.09 : 0.03)! + jitter;
      _setTheirs(Offset(at.dx.clamp(0.0, 1.0), at.dy.clamp(0.0, 1.0)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.watch<Store>();
    final name = store.partnerFirst;
    final here = _partnerHere;
    final connected = store.isDemo || _live;
    final String status;
    if (!connected) {
      status = store.paired ? 'Connecting to $name' : 'Pair with $name to touch live';
    } else if (_joined) {
      status = 'You two are touching';
    } else if (_theirs != null) {
      status = '$name is touching the screen';
    } else if (here) {
      status = '$name is here';
    } else {
      status = 'Waiting for $name to open this';
    }
    return AppPage(
      title: 'Hold to touch',
      child: LayoutBuilder(
        builder: (context, box) {
          final side = math.max(120.0, math.min(math.min(box.maxWidth - 40, box.maxHeight - 170), 440.0));
          return Column(
            children: [
              const Spacer(),
              SizedBox.square(
                dimension: side,
                child: Listener(
                  key: _padKey,
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) => _down(e.localPosition, Size.square(side)),
                  onPointerMove: (e) => _move(e.localPosition, Size.square(side)),
                  onPointerUp: (_) => _up(),
                  onPointerCancel: (_) => _up(),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _PadPainter(
                            repaint: _tick,
                            ripples: _ripples,
                            mine: _mine,
                            theirs: _theirs,
                            joined: _joined,
                            accent: c.accent,
                            partner: c.shift(-70),
                            glow: c.glow,
                            dark: c.dark,
                            still: Motion.off(context),
                          ),
                        ),
                      ),
                      Center(
                        child: IgnorePointer(
                          child: AnimatedOpacity(
                            duration: Motion.medium,
                            opacity: _mine == null && _theirs == null ? 1 : 0,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.fingerprint_rounded, size: 46, color: c.accent.withValues(alpha: 0.8)),
                                const SizedBox(height: 10),
                                Text('Hold your finger here', style: context.tt.titleMedium),
                                const SizedBox(height: 2),
                                Text('$name feels it while you hold', style: context.tt.bodySmall),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (_joined && _mine != null && _theirs != null)
                        Positioned(
                          left: (_mine!.dx + _theirs!.dx) / 2 * side - 22,
                          top: (_mine!.dy + _theirs!.dy) / 2 * side - 22,
                          child: IgnorePointer(
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: 1),
                              duration: const Duration(milliseconds: 520),
                              curve: Curves.elasticOut,
                              builder: (context, v, child) => Transform.scale(scale: v, child: child),
                              child: const Pulse(child: Icon(Icons.favorite_rounded, size: 44, color: Colors.white)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: Motion.medium,
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: here && connected ? c.ok : c.faint,
                      boxShadow: here && connected ? [BoxShadow(color: c.ok.withValues(alpha: 0.5), blurRadius: 8)] : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedSwitcher(
                    duration: Motion.medium,
                    child: Text(status, key: ValueKey(status), style: context.tt.titleSmall),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: pagePad),
                child: Text('Works while you both have this open.', textAlign: TextAlign.center, style: context.tt.bodySmall),
              ),
              const Spacer(),
              SizedBox(height: 16 + MediaQuery.paddingOf(context).bottom),
            ],
          );
        },
      ),
    );
  }
}

class _PadPainter extends CustomPainter {
  _PadPainter({
    required Listenable repaint,
    required this.ripples,
    required this.mine,
    required this.theirs,
    required this.joined,
    required this.accent,
    required this.partner,
    required this.glow,
    required this.dark,
    required this.still,
  }) : super(repaint: repaint);

  final List<_Ripple> ripples;
  final Offset? mine;
  final Offset? theirs;
  final bool joined;
  final Color accent;
  final Color partner;
  final Color glow;
  final bool dark;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final now = DateTime.now();
    final t = still ? 0.0 : (now.millisecondsSinceEpoch % 4000) / 4000;
    final rect = Offset.zero & size;
    final r = RRect.fromRectAndRadius(rect, Radius.circular(size.width * 0.14));
    final breathe = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
    canvas.drawRRect(
      r.inflate(10 + 6 * breathe),
      Paint()
        ..color = accent.withValues(alpha: 0.1 + 0.06 * breathe)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(glow, Colors.white, dark ? 0.0 : 0.55)!.withValues(alpha: dark ? 0.34 : 0.9),
            accent.withValues(alpha: dark ? 0.16 : 0.18),
            accent.withValues(alpha: dark ? 0.08 : 0.08),
          ],
          stops: const [0, 0.65, 1],
        ).createShader(rect),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = (dark ? Colors.white : accent).withValues(alpha: dark ? 0.12 : 0.22),
    );
    final center = rect.center;
    for (var i = 0; i < 3; i++) {
      final phase = (t + i / 3) % 1;
      canvas.drawCircle(
        center,
        size.width * (0.12 + 0.32 * phase),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = accent.withValues(alpha: 0.14 * (1 - phase)),
      );
    }

    canvas.save();
    canvas.clipRRect(r);
    for (final ripple in ripples) {
      final age = now.difference(ripple.born).inMilliseconds / 1700;
      if (age > 1) continue;
      final e = Curves.easeOutCubic.transform(age.clamp(0.0, 1.0));
      final at = Offset(ripple.at.dx * size.width, ripple.at.dy * size.height);
      canvas.drawCircle(
        at,
        18 + size.width * 0.36 * e,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * (1 - e) + 0.6
          ..color = (ripple.mine ? accent : partner).withValues(alpha: 0.65 * (1 - e)),
      );
    }
    if (joined && mine != null && theirs != null) {
      final mid = Offset((mine!.dx + theirs!.dx) / 2 * size.width, (mine!.dy + theirs!.dy) / 2 * size.height);
      final pulse = 0.5 + 0.5 * math.sin(t * 8 * math.pi);
      final radius = size.width * (0.26 + 0.05 * pulse);
      canvas.drawCircle(
        mid,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.white.withValues(alpha: 0.85), glow.withValues(alpha: 0.6), accent.withValues(alpha: 0)],
            stops: const [0, 0.35, 1],
          ).createShader(Rect.fromCircle(center: mid, radius: radius)),
      );
    }
    canvas.restore();

    void finger(Offset? p, Color color) {
      if (p == null) return;
      final at = Offset(p.dx * size.width, p.dy * size.height);
      const radius = 42.0;
      canvas.drawCircle(
        at,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [Colors.white, color.withValues(alpha: 0.75), color.withValues(alpha: 0)],
            stops: const [0, 0.32, 1],
          ).createShader(Rect.fromCircle(center: at, radius: radius)),
      );
    }

    finger(theirs, partner);
    finger(mine, accent);
  }

  @override
  bool shouldRepaint(_PadPainter old) => true;
}

class TouchListener extends StatefulWidget {
  const TouchListener({super.key, required this.child});

  final Widget child;

  @override
  State<TouchListener> createState() => _TouchListenerState();
}

class _TouchListenerState extends State<TouchListener> {
  Store? _store;
  final Set<String> _knownMessages = {};
  bool _primed = false;
  bool _sheetOpen = false;
  bool _queued = false;
  OverlayEntry? _entry;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = context.read<Store>();
    if (_store != store) {
      _store?.removeListener(_onStore);
      _store = store;
      store.addListener(_onStore);
      _prime();
    }
  }

  @override
  void dispose() {
    _store?.removeListener(_onStore);
    _entry?.remove();
    _entry = null;
    super.dispose();
  }

  void _prime() {
    final store = _store;
    if (store == null || !store.signedIn) return;
    _knownMessages
      ..clear()
      ..addAll(store.all(Kind.message).map((m) => m.id));
    _primed = true;
    _schedule();
  }

  void _onStore() => _schedule();

  void _schedule() {
    if (_queued) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (mounted) _check();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _check() {
    final store = _store;
    if (store == null || !store.signedIn || store.solo) return;
    if (!_primed) {
      _prime();
      return;
    }
    _checkTouches(store);
    _checkMessages(store);
  }

  void _checkTouches(Store store) {
    final seenId = store.account('touchSeen');
    final seenAt = seenId is String ? store.find(seenId)?.createdAt : null;
    final now = DateTime.now();
    final floor = seenAt ?? now.subtract(const Duration(minutes: 10));
    Item? newest;
    for (final t in store.all(Kind.touch)) {
      if (store.isMine(t) || !t.createdAt.isAfter(floor)) continue;
      if (now.difference(t.createdAt).inHours >= 12) continue;
      if (newest == null || t.createdAt.isAfter(newest.createdAt)) newest = t;
    }
    if (newest == null) return;
    store.setAccount('touchSeen', newest.id, notify: false);
    final fresh = now.difference(newest.createdAt).inMinutes < 3;
    final pattern = touchPattern(newest.s('pattern'));
    final reply = newest.s('reply');
    if (fresh) playTouch(pattern.id);
    final name = store.partnerFirst;
    if (pattern.id == 'needyou' && reply.isEmpty) {
      _hideBanner();
      _needYou(newest);
      return;
    }
    final String title;
    final String body;
    if (reply == 'okay') {
      title = '$name is okay';
      body = 'Answered your touch';
    } else if (reply == 'callme') {
      title = '$name is calling you now';
      body = 'Answered your touch';
    } else {
      title = '$name ${pattern.sent}';
      body = 'Tap to send one back';
    }
    _showBanner(
      leading: TouchGlyph(pattern: pattern, loop: true, size: 40),
      title: title,
      body: body,
      onTap: reply.isEmpty ? () => showTouchSheet(_hostContext) : null,
    );
  }

  void _checkMessages(Store store) {
    final fresh = <Item>[];
    for (final m in store.all(Kind.message)) {
      if (_knownMessages.add(m.id) && !store.isMine(m)) fresh.add(m);
    }
    if (fresh.isEmpty || ChatPresence.isOpen || !chatAvailable(store)) return;
    final now = DateTime.now();
    fresh.removeWhere((m) => m.b('seen') || m.type == 'touch' || m.s('via') == 'touch' || now.difference(m.createdAt).inMinutes.abs() >= 5);
    if (fresh.isEmpty) return;
    fresh.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final last = fresh.last;
    final more = fresh.length > 1 ? ' and ${fresh.length - 1} more' : '';
    Haptic.light();
    _showBanner(
      leading: const PersonAvatar(me: false, size: 38),
      title: '${store.partnerFirst}$more',
      body: messagePreview(store, last),
      onTap: () => openChat(_hostContext),
    );
  }

  BuildContext get _hostContext {
    if (Navigator.maybeOf(context) != null) return context;
    return rootNav.currentContext ?? context;
  }

  OverlayState? get _overlay => rootNav.currentState?.overlay ?? Overlay.maybeOf(context, rootOverlay: true);

  void _hideBanner() {
    _entry?.remove();
    _entry = null;
  }

  void _showBanner({required Widget leading, required String title, required String body, VoidCallback? onTap}) {
    final overlay = _overlay;
    if (overlay == null) return;
    _hideBanner();
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _TopBanner(
        leading: leading,
        title: title,
        body: body,
        onTap: onTap,
        onDone: () {
          if (_entry == entry) {
            entry.remove();
            _entry = null;
          }
        },
      ),
    );
    _entry = entry;
    overlay.insert(entry);
  }

  Future<void> _needYou(Item touch) async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    final host = _hostContext;
    final store = context.read<Store>();
    final name = store.partnerFirst;
    final pattern = touchPattern('needyou');
    Future<void> answer(BuildContext sheet, String reply) async {
      Haptic.success();
      store.replyTouch(touch, reply);
      stopTouch();
      Navigator.of(sheet).pop();
      if (host.mounted) toast(host, reply == 'callme' ? 'Told $name you are calling.' : 'Told $name you are okay.');
    }

    await showSheet<void>(
      host,
      title: '$name needs you',
      subtitle: 'Sent ${ago(touch.createdAt)}',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Center(child: TouchGlyph(pattern: pattern, loop: true, size: 84)),
          const SizedBox(height: 22),
          Text(
            '$name sent an urgent touch. Let them know you have seen it.',
            textAlign: TextAlign.center,
            style: sheet.tt.bodyMedium?.copyWith(color: sheet.c.muted),
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: 'Calling you now', icon: Icons.call_rounded, onPressed: () => answer(sheet, 'callme')),
          const SizedBox(height: 10),
          SecondaryButton(label: 'I am okay', icon: Icons.check_rounded, onPressed: () => answer(sheet, 'okay')),
        ],
      ),
    );
    stopTouch();
    _sheetOpen = false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _TopBanner extends StatefulWidget {
  const _TopBanner({required this.leading, required this.title, required this.body, required this.onDone, this.onTap});

  final Widget leading;
  final String title;
  final String body;
  final VoidCallback? onTap;
  final VoidCallback onDone;

  @override
  State<_TopBanner> createState() => _TopBannerState();
}

class _TopBannerState extends State<_TopBanner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    reverseDuration: const Duration(milliseconds: 260),
  );
  Timer? _timer;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _timer = Timer(const Duration(milliseconds: 4600), dismiss);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  Future<void> dismiss() async {
    if (_leaving) return;
    _leaving = true;
    _timer?.cancel();
    if (mounted) await _c.reverse();
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final top = MediaQuery.paddingOf(context).top + 10;
    final slide = CurvedAnimation(parent: _c, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic);
    return Stack(
      children: [
        Positioned(
          top: top,
          left: 12,
          right: 12,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, child) => Opacity(
                  opacity: _c.value.clamp(0.0, 1.0),
                  child: Transform.translate(offset: Offset(0, -(1 - slide.value) * (top + 90)), child: child),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: Semantics(
                    liveRegion: true,
                    button: widget.onTap != null,
                    label: '${widget.title}. ${widget.body}',
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        final tap = widget.onTap;
                        dismiss();
                        if (tap != null) {
                          Haptic.light();
                          tap();
                        }
                      },
                      onVerticalDragEnd: (d) {
                        if ((d.primaryVelocity ?? 0) < -100) dismiss();
                      },
                      child: Frosted(
                        strong: true,
                        radius: BorderRadius.circular(22),
                        padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
                        child: Row(
                          children: [
                            widget.leading,
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
                                  const SizedBox(height: 1),
                                  Text(
                                    widget.body,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.tt.bodySmall?.copyWith(color: c.ink.withValues(alpha: 0.72)),
                                  ),
                                ],
                              ),
                            ),
                            if (widget.onTap != null) ...[const SizedBox(width: 6), Icon(Icons.chevron_right_rounded, size: 20, color: c.faint)],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
