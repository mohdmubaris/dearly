import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/content.dart';
import '../../ui/glass.dart';
import '../../ui/motion.dart';
import '../../ui/theme.dart';
import 'common.dart';

class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key});

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> {
  String _deck = '';
  List<String> _cards = [];
  int _index = 0;
  bool _forward = true;

  @override
  void initState() {
    super.initState();
    if (Live.decks.isNotEmpty) _open(Live.decks.keys.first);
  }

  void _open(String deck) {
    _deck = deck;
    _cards = [...?Live.decks[deck]]..shuffle();
    _index = 0;
    _forward = true;
  }

  void _step(int by) {
    if (_cards.isEmpty) return;
    Haptic.light();
    setState(() {
      _forward = by > 0;
      _index = (_index + by) % _cards.length;
      if (_index < 0) _index += _cards.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    if (_cards.isEmpty) {
      return const GamePage(
        title: 'Talk cards',
        child: Padding(
          padding: EdgeInsets.only(top: 30),
          child: EmptyState(icon: Icons.forum_rounded, title: 'No cards yet'),
        ),
      );
    }
    final tilt = (math.Random(_index * 31 + _deck.hashCode).nextDouble() - 0.5) * 0.05;
    return GamePage(
      title: 'Talk cards',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final deck in Live.decks.keys)
                Pill(label: deck, selected: deck == _deck, onTap: () => setState(() => _open(deck))),
            ],
          ),
          const SizedBox(height: 26),
          Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: -0.05,
                child: Container(
                  height: 320,
                  margin: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(gradient: d.wash, borderRadius: BorderRadius.circular(32)),
                ),
              ),
              AnimatedSwitcher(
                duration: Motion.medium,
                switchInCurve: Motion.curve,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(begin: Offset(_forward ? 0.12 : -0.12, 0), end: Offset.zero).animate(animation),
                    child: child,
                  ),
                ),
                child: Transform.rotate(
                  key: ValueKey('$_deck$_index'),
                  angle: tilt,
                  child: Glass(
                    radius: 32,
                    strong: true,
                    padding: const EdgeInsets.fromLTRB(26, 22, 26, 22),
                    onTap: () => _step(1),
                    child: SizedBox(
                      height: 276,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Tag(_deck, icon: Icons.forum_rounded),
                              const Spacer(),
                              Text('${_index + 1} / ${_cards.length}', style: context.tt.bodySmall),
                            ],
                          ),
                          Expanded(
                            child: Center(
                              child: Text(
                                _cards[_index],
                                textAlign: TextAlign.center,
                                style: Fonts.display(size: 31, color: d.ink, height: 1.16),
                              ),
                            ),
                          ),
                          Center(child: Icon(Icons.favorite_rounded, size: 18, color: d.primary.withValues(alpha: 0.5))),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          Row(
            children: [
              IconBtn(icon: Icons.arrow_back_rounded, tooltip: 'Previous card', onTap: () => _step(-1), size: 54),
              const SizedBox(width: 12),
              Expanded(
                child: PrimaryButton(label: 'Next card', icon: Icons.arrow_forward_rounded, onPressed: () => _step(1)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
