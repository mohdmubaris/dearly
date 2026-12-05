import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/content.dart';
import '../../ui/glass.dart';
import '../../ui/motion.dart';
import '../../ui/theme.dart';
import '../bucket.dart';
import '../days.dart';
import 'common.dart';

class SpinnerScreen extends StatefulWidget {
  const SpinnerScreen({super.key});

  @override
  State<SpinnerScreen> createState() => _SpinnerScreenState();
}

class _SpinnerScreenState extends State<SpinnerScreen> with SingleTickerProviderStateMixin {
  static const _slots = 8;
  static const _all = 'All';
  static const _icons = [
    Icons.favorite_rounded,
    Icons.restaurant_rounded,
    Icons.movie_rounded,
    Icons.park_rounded,
    Icons.music_note_rounded,
    Icons.local_cafe_rounded,
    Icons.star_rounded,
    Icons.card_giftcard_rounded,
  ];

  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));
  double _from = 0;
  double _to = 0;
  String _tag = _all;
  List<DateIdea> _ideas = [];
  DateIdea? _picked;
  bool _spinning = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _load() {
    _ideas = ([...Live.ideas.where((i) => _tag == _all || i.tag == _tag)]..shuffle()).take(_slots).toList();
    _picked = null;
  }

  void _spin() {
    if (_spinning || _ideas.isEmpty) return;
    final r = math.Random();
    final slot = r.nextInt(_slots);
    const turn = 2 * math.pi;
    const seg = turn / _slots;
    final desired = (turn - (slot * seg + seg / 2)) % turn;
    var delta = desired - _to % turn;
    if (delta < 0) delta += turn;
    final jitter = (r.nextDouble() - 0.5) * seg * 0.6;
    final idea = _ideas[slot % _ideas.length];
    Haptic.light();
    setState(() {
      _from = _to;
      _to = _to + delta + jitter + turn * (4 + r.nextInt(3));
      _spinning = true;
      _picked = null;
    });
    void land() {
      if (!mounted) return;
      Haptic.success();
      setState(() {
        _spinning = false;
        _picked = idea;
      });
      Celebrate.hearts(context, count: 12);
    }

    if (Motion.off(context)) {
      _c.value = 1;
      land();
    } else {
      _c.forward(from: 0).whenComplete(land);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final tags = [_all, ...{for (final i in Live.ideas) i.tag}];
    if (Live.ideas.isEmpty) {
      return const GamePage(
        title: 'Date spinner',
        child: Padding(
          padding: EdgeInsets.only(top: 30),
          child: EmptyState(icon: Icons.casino_rounded, title: 'No date ideas yet'),
        ),
      );
    }
    final picked = _picked;
    return GamePage(
      title: 'Date spinner',
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in tags)
                Pill(
                  label: tag,
                  selected: tag == _tag,
                  onTap: _spinning
                      ? null
                      : () => setState(() {
                          _tag = tag;
                          _load();
                        }),
                ),
            ],
          ),
          const SizedBox(height: 30),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: Tap(
                      onTap: _spin,
                      radius: 999,
                      scale: 0.98,
                      haptic: false,
                      child: AnimatedBuilder(
                        animation: _c,
                        builder: (context, child) => Transform.rotate(
                          angle: _from + (_to - _from) * Curves.easeOutQuart.transform(_c.value),
                          child: child,
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: d.primary.withValues(alpha: d.dark ? 0.35 : 0.28),
                                blurRadius: 40,
                                offset: const Offset(0, 18),
                                spreadRadius: -10,
                              ),
                            ],
                          ),
                          child: CustomPaint(
                            painter: _WheelPainter(_slots, d.primary, d.secondary),
                            child: Stack(
                              children: [
                                for (var i = 0; i < _slots; i++)
                                  Positioned.fill(
                                    child: Transform.rotate(
                                      angle: (i + 0.5) * 2 * math.pi / _slots,
                                      child: Align(
                                        alignment: const Alignment(0, -0.7),
                                        child: Icon(_icons[i % _icons.length], color: Colors.white, size: 26),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        color: d.bg2,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                      ),
                      child: Beat(child: Icon(Icons.favorite_rounded, color: d.primary, size: 28)),
                    ),
                  ),
                  Positioned(
                    top: -12,
                    child: IgnorePointer(
                      child: CustomPaint(size: const Size(30, 36), painter: _PointerPainter(d.ink, d.bg2)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 26),
          AnimatedSwitcher(
            duration: Motion.medium,
            switchInCurve: Motion.spring,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(animation), child: child),
            ),
            child: picked == null
                ? PrimaryButton(
                    key: const ValueKey('spin'),
                    label: _spinning ? 'Spinning' : 'Spin',
                    icon: Icons.casino_rounded,
                    onPressed: _spinning ? null : _spin,
                    expand: false,
                  )
                : Glass(
                    key: ValueKey(picked.text),
                    radius: 28,
                    strong: true,
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                    child: Column(
                      children: [
                        Tag(picked.tag, icon: Icons.auto_awesome_rounded),
                        const SizedBox(height: 12),
                        Text(
                          picked.text,
                          textAlign: TextAlign.center,
                          style: Fonts.display(size: 28, color: d.ink, height: 1.15),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            SoftButton(
                              label: 'Add to bucket list',
                              icon: Icons.flag_rounded,
                              onPressed: () => editBucket(context, title: picked.text),
                            ),
                            SoftButton(
                              label: 'Remind us',
                              icon: Icons.notifications_rounded,
                              onPressed: () => editReminder(context, title: picked.text),
                            ),
                            SoftButton(label: 'Spin again', icon: Icons.refresh_rounded, onPressed: _spin, ghost: true),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter(this.slots, this.a, this.b);

  final int slots;
  final Color a;
  final Color b;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final seg = 2 * math.pi / slots;
    for (var i = 0; i < slots; i++) {
      final paint = Paint()..color = Color.lerp(a, b, i.isEven ? 0.0 : 0.72)!;
      canvas.drawArc(rect, -math.pi / 2 + i * seg, seg, true, paint);
    }
    final divider = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeWidth = 2;
    for (var i = 0; i < slots; i++) {
      final angle = -math.pi / 2 + i * seg;
      canvas.drawLine(center, center + Offset(math.cos(angle), math.sin(angle)) * radius, divider);
    }
    canvas.drawCircle(
      center,
      radius - 3,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = Colors.white.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.a != a || old.b != b || old.slots != slots;
}

class _PointerPainter extends CustomPainter {
  _PointerPainter(this.fill, this.edge);

  final Color fill;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.5, size.height)
      ..lineTo(size.width * 0.06, size.height * 0.28)
      ..quadraticBezierTo(0, 0, size.width * 0.28, 0)
      ..lineTo(size.width * 0.72, 0)
      ..quadraticBezierTo(size.width, 0, size.width * 0.94, size.height * 0.28)
      ..close();
    canvas.drawShadow(path, Colors.black, 4, true);
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = edge,
    );
  }

  @override
  bool shouldRepaint(_PointerPainter old) => old.fill != fill || old.edge != edge;
}
