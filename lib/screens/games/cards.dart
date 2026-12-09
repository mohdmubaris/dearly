import 'package:material_ui/material_ui.dart';

import '../../core/content.dart';
import '../../ui/anim.dart';
import '../../ui/kit.dart';
import '../../ui/style.dart';
import 'common.dart';

class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key});

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> {
  static const _title = 'Questions to ask';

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
    final c = context.c;
    if (_cards.isEmpty) {
      return const GamePage(
        title: _title,
        child: EmptyState(icon: Icons.forum_rounded, title: 'No questions yet', message: 'Questions to talk about together will show here. Check back soon.'),
      );
    }
    final still = Motion.off(context);
    return GamePage(
      title: _title,
      intro: 'Pick a topic, read the question out loud and take turns to answer.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [for (final deck in Live.decks.keys) Pill(label: deck, selected: deck == _deck, onTap: () => setState(() => _open(deck)))],
          ),
          const SizedBox(height: 20),
          AnimatedSwitcher(
            duration: still ? Duration.zero : Motion.medium,
            switchInCurve: Motion.curve,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(begin: Offset(_forward ? 0.06 : -0.06, 0), end: Offset.zero).animate(animation),
                child: child,
              ),
            ),
            child: Pressable(
              key: ValueKey('$_deck$_index'),
              onTap: () => _step(1),
              radius: 24,
              haptic: false,
              child: Panel(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        TagLabel(_deck, icon: Icons.forum_rounded),
                        const Spacer(),
                        Text('${_index + 1} of ${_cards.length}', style: context.tt.bodySmall),
                      ],
                    ),
                    Container(
                      constraints: const BoxConstraints(minHeight: 230),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(_cards[_index], textAlign: TextAlign.center, style: context.tt.headlineSmall?.copyWith(fontSize: 23, height: 1.3)),
                    ),
                    Text(
                      'Tap the card for the next question',
                      textAlign: TextAlign.center,
                      style: context.tt.bodySmall?.copyWith(color: c.faint),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(label: 'Previous', icon: Icons.arrow_back_rounded, onPressed: () => _step(-1)),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: PrimaryButton(label: 'Next question', onPressed: () => _step(1)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
