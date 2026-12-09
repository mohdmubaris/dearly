import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/chat.dart';
import '../data/store.dart';
import '../screens/chat.dart';
import 'anim.dart';
import 'kit.dart';
import 'style.dart';

class ChatFab extends StatefulWidget {
  const ChatFab({super.key});

  @override
  State<ChatFab> createState() => _ChatFabState();
}

class _ChatFabState extends State<ChatFab> with TickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  late final AnimationController _wiggle = AnimationController(vsync: this, duration: const Duration(milliseconds: 760));
  int _last = -1;

  @override
  void initState() {
    super.initState();
    _bob.value = 0;
    _wiggle.value = 0;
  }

  @override
  void dispose() {
    _bob.dispose();
    _wiggle.dispose();
    super.dispose();
  }

  void _react(int unread, bool still) {
    final before = _last;
    _last = unread;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (unread > 0 && !still) {
        if (!_bob.isAnimating) _bob.repeat(reverse: true);
      } else if (_bob.isAnimating || _bob.value != 0) {
        _bob.animateTo(0, duration: Motion.medium);
      }
      if (before >= 0 && unread > before && !still) _wiggle.forward(from: 0);
    });
  }

  void _open() {
    Haptic.light();
    final box = context.findRenderObject();
    Offset? origin;
    if (box is RenderBox && box.hasSize) origin = box.localToGlobal(box.size.center(Offset.zero));
    openChat(context, origin: origin);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    if (!chatAvailable(store)) {
      if (_bob.isAnimating) _bob.stop();
      _last = -1;
      return const SizedBox.shrink();
    }
    final c = context.c;
    final unread = store.unreadCount;
    final still = Motion.off(context);
    if (unread != _last) _react(unread, still);
    final name = store.partnerFirst;
    final label = unread == 0 ? 'Chat with $name' : 'Chat with $name, $unread unread';
    final badge = unread > 99 ? '99+' : '$unread';

    final button = DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: c.accent.withValues(alpha: c.dark ? 0.4 : 0.34),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: c.dark ? 0.3 : 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            width: 58,
            height: 58,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.dark ? Colors.white.withValues(alpha: 0.1) : Colors.white.withValues(alpha: 0.5),
              border: Border.all(color: Colors.white.withValues(alpha: c.dark ? 0.16 : 0.85), width: 1.2),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: c.gradient),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          center: const Alignment(-0.45, -0.6),
                          radius: 0.9,
                          colors: [Colors.white.withValues(alpha: 0.38), Colors.white.withValues(alpha: 0)],
                        ),
                      ),
                    ),
                  ),
                  const Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: 'Chat with $name',
        child: AnimatedBuilder(
          animation: Listenable.merge([_bob, _wiggle]),
          builder: (context, child) {
            final lift = Curves.easeInOut.transform(_bob.value) * 5;
            final w = _wiggle.value;
            final turn = _wiggle.isAnimating ? math.sin(w * math.pi * 6) * 0.2 * (1 - w) : 0.0;
            final squash = _wiggle.isAnimating ? 1 + 0.08 * math.sin(w * math.pi) : 1.0;
            return Transform.translate(
              offset: Offset(0, -lift),
              child: Transform.rotate(
                angle: turn,
                child: Transform.scale(scale: squash, child: child),
              ),
            );
          },
          child: SizedBox(
            width: 58,
            height: 58,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Pressable(onTap: _open, radius: 99, haptic: false, child: button),
                Positioned(
                  top: -5,
                  right: -5,
                  child: IgnorePointer(
                    child: AnimatedScale(
                      scale: unread > 0 ? 1 : 0,
                      duration: unread > 0 ? const Duration(milliseconds: 560) : Motion.fast,
                      curve: unread > 0 ? Curves.elasticOut : Curves.easeIn,
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(unread),
                        tween: Tween(begin: still ? 1 : 1.35, end: 1),
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.easeOutBack,
                        builder: (context, v, child) => Transform.scale(scale: v, child: child),
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 22),
                          height: 22,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: c.accent.withValues(alpha: 0.25)),
                            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 8, offset: const Offset(0, 3))],
                          ),
                          child: Text(
                            badge,
                            style: TextStyle(
                              color: c.accent,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              height: 1,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
