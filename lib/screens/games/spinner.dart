import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../core/content.dart';
import '../../ui/anim.dart';
import '../../ui/kit.dart';
import '../../ui/style.dart';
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
    final c = context.c;
    const title = 'Date idea picker';
    const intro = 'Spin the wheel to choose what to do. Save the idea you like.';
    if (Live.ideas.isEmpty) {
      return const GamePage(
        title: title,
        intro: intro,
        child: EmptyState(icon: Icons.casino_outlined, title: 'No date ideas yet', message: 'Ideas for things to do together show up here. Check back soon.'),
      );
    }
    final tags = [
      _all,
      ...{for (final i in Live.ideas) i.tag},
    ];
    final picked = _picked;
    final labels = [for (var i = 0; i < _slots; i++) _ideas.isEmpty ? '' : _ideas[i % _ideas.length].text];

    return GamePage(
      title: title,
      intro: intro,
      child: Column(
        children: [
          Text('Kind of date', style: context.tt.labelMedium?.copyWith(color: c.muted)),
          const SizedBox(height: 8),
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
          const SizedBox(height: 28),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 330),
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: Semantics(
                      button: true,
                      enabled: !_spinning,
                      label: 'Spin the wheel',
                      onTap: _spinning ? null : _spin,
                      excludeSemantics: true,
                      child: Pressable(
                        onTap: _spin,
                        radius: 999,
                        haptic: false,
                        child: AnimatedBuilder(
                          animation: _c,
                          builder: (context, child) => Transform.rotate(angle: _from + (_to - _from) * Curves.easeOutQuart.transform(_c.value), child: child),
                          child: CustomPaint(
                            size: Size.infinite,
                            painter: _WheelPainter(
                              labels: labels,
                              fills: [c.accent, c.soft, c.sunken],
                              inks: [c.onAccent, c.ink, c.ink],
                              rim: c.line,
                              style: context.tt.labelSmall ?? const TextStyle(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: c.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.line),
                      ),
                      child: Icon(Icons.favorite_rounded, color: c.accent, size: 26),
                    ),
                  ),
                  Positioned(
                    top: -10,
                    child: IgnorePointer(
                      child: CustomPaint(size: const Size(28, 32), painter: _PointerPainter(c.ink, c.surface)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          AnimatedSwitcher(
            duration: Motion.medium,
            switchInCurve: Motion.curve,
            child: picked == null
                ? Padding(
                    key: const ValueKey('hint'),
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('Tap the wheel or the button below to spin.', textAlign: TextAlign.center, style: context.tt.bodySmall),
                  )
                : Panel(
                    key: ValueKey(picked.text),
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('The wheel picked', style: context.tt.labelMedium?.copyWith(color: c.muted)),
                            ),
                            TagLabel(picked.tag),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(picked.text, style: context.tt.titleLarge?.copyWith(fontSize: 20, height: 1.3)),
                        const SizedBox(height: 16),
                        PrimaryButton(
                          label: 'Plan it',
                          icon: Icons.event_available_rounded,
                          onPressed: () => editDay(context, type: 'custom', title: picked.text),
                        ),
                        const SizedBox(height: 10),
                        SecondaryButton(
                          label: 'Add to bucket list',
                          icon: Icons.flag_outlined,
                          onPressed: () => editBucket(context, title: picked.text),
                        ),
                        const SizedBox(height: 10),
                        SecondaryButton(
                          label: 'Set a reminder',
                          icon: Icons.notifications_none_rounded,
                          onPressed: () => editReminder(context, title: picked.text),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: _spinning
                ? 'Spinning'
                : picked == null
                ? 'Spin the wheel'
                : 'Spin again',
            icon: picked == null ? Icons.casino_outlined : Icons.refresh_rounded,
            onPressed: _spinning ? null : _spin,
          ),
        ],
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({required this.labels, required this.fills, required this.inks, required this.rim, required this.style});

  final List<String> labels;
  final List<Color> fills;
  final List<Color> inks;
  final Color rim;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    final slots = labels.length;
    if (slots == 0) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final seg = 2 * math.pi / slots;
    for (var i = 0; i < slots; i++) {
      canvas.drawArc(rect, -math.pi / 2 + i * seg, seg, true, Paint()..color = fills[i % fills.length]);
    }
    final divider = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.5;
    for (var i = 0; i < slots; i++) {
      final angle = -math.pi / 2 + i * seg;
      canvas.drawLine(center, center + Offset(math.cos(angle), math.sin(angle)) * radius, divider);
    }
    canvas.drawCircle(
      center,
      radius - 0.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = rim,
    );
    final inner = radius * 0.3;
    final outer = radius * 0.9;
    final width = outer - inner;
    for (var i = 0; i < slots; i++) {
      final text = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: style.copyWith(color: inks[i % inks.length], fontSize: radius * 0.074, height: 1.15, letterSpacing: 0),
        ),
        textAlign: TextAlign.end,
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '…',
      )..layout(minWidth: width, maxWidth: width);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(-math.pi / 2 + (i + 0.5) * seg);
      text.paint(canvas, Offset(inner, -text.height / 2));
      canvas.restore();
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      !listEquals(old.labels, labels) || !listEquals(old.fills, fills) || !listEquals(old.inks, inks) || old.rim != rim || old.style != style;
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
