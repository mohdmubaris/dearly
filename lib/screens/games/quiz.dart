import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/content.dart';
import '../../core/models.dart';
import '../../data/store.dart';
import '../../ui/glass.dart';
import '../../ui/motion.dart';
import '../../ui/theme.dart';
import 'common.dart';

const _prompts = {
  'food': 'Which dish does {n} love?',
  'drinks': 'Which drink would {n} order?',
  'places': 'Which place does {n} love?',
  'colors': 'Which colour does {n} love?',
  'style': 'Which one is {n}\'s style?',
  'flowers': 'Which flowers does {n} love?',
  'music': 'What does {n} listen to?',
  'movies': 'What does {n} love to watch?',
  'love': 'What is {n}\'s love language?',
  'little': 'Which little thing is so {n}?',
};

class _Question {
  _Question(this.prompt, this.options, this.answer, this.icon);

  final String prompt;
  final List<String> options;
  final int answer;
  final IconData icon;
}

List<_Question> _build(Store store, bool aboutMe) {
  final r = math.Random();
  final name = aboutMe ? (store.myFirst.isEmpty ? 'your partner' : store.myFirst) : store.partnerFirst;
  final out = <_Question>[];
  for (final entry in _prompts.entries) {
    final facts = store
        .facts(aboutPartner: !aboutMe, category: entry.key)
        .where((f) => f.text.trim().isNotEmpty && !(aboutMe && f.isPrivate))
        .toList()
      ..shuffle(r);
    if (facts.isEmpty) continue;
    final known = {for (final f in facts) f.text.trim().toLowerCase()};
    final decoys = (quizDecoys[entry.key] ?? const <String>[]).where((x) => !known.contains(x.toLowerCase())).toList();
    if (decoys.length < 3) continue;
    for (final f in facts.take(2)) {
      decoys.shuffle(r);
      final right = f.text.trim();
      final options = [right, ...decoys.take(3)]..shuffle(r);
      out.add(_Question(
        entry.value.replaceAll('{n}', name),
        options,
        options.indexOf(right),
        choiceOf(factCategories, entry.key).icon,
      ));
    }
  }
  out.shuffle(r);
  return out.take(8).toList();
}

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  bool _aboutMe = false;
  List<_Question> _questions = [];
  int _index = 0;
  int _score = 0;
  int? _picked;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _questions = _build(context.read<Store>(), _aboutMe);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _restart() {
    _timer?.cancel();
    setState(() {
      _questions = _build(context.read<Store>(), _aboutMe);
      _index = 0;
      _score = 0;
      _picked = null;
    });
  }

  void _pick(int choice) {
    if (_picked != null || _index >= _questions.length) return;
    final right = choice == _questions[_index].answer;
    if (right) {
      Haptic.success();
    } else {
      Haptic.heavy();
    }
    setState(() {
      _picked = choice;
      if (right) _score++;
    });
    _timer = Timer(const Duration(milliseconds: 950), () {
      if (!mounted) return;
      setState(() {
        _picked = null;
        _index++;
      });
      if (_index >= _questions.length) _finish();
    });
  }

  void _finish() {
    final store = context.read<Store>();
    store.add(Kind.game, {
      'game': 'quiz',
      'status': 'done',
      'score': _score,
      'total': _questions.length,
      'about': _aboutMe ? store.me : store.partnerId,
      'p1': store.me,
      'p2': store.partnerId,
      'turn': '',
      'winner': '',
    });
    if (_score * 4 >= _questions.length * 3) Celebrate.hearts(context, count: 22);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final name = store.partnerFirst;
    final total = _questions.length;

    Widget body;
    if (total < 3) {
      body = Padding(
        padding: const EdgeInsets.only(top: 30),
        child: EmptyState(
          icon: Icons.psychology_rounded,
          title: _aboutMe ? 'Save a few of your own favourites to play' : 'Save a few of $name\'s favourites to play',
          action: 'Add favourites',
          onAction: () => context.read<Nav>().go(Nav.partner),
        ),
      );
    } else if (_index >= total) {
      final percent = (_score / total * 100).round();
      final who = _aboutMe ? '$name knows you' : 'You know $name';
      body = Column(
        children: [
          const SizedBox(height: 10),
          Ring(
            progress: _score / total,
            size: 160,
            stroke: 14,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$_score / $total', style: Fonts.display(size: 44, color: d.ink)),
                Text('right', style: context.tt.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            percent >= 85
                ? '$who by heart'
                : percent >= 55
                ? '$who pretty well'
                : 'Time to take a few notes',
            textAlign: TextAlign.center,
            style: context.tt.titleLarge,
          ),
          const SizedBox(height: 22),
          PrimaryButton(label: 'Play again', icon: Icons.refresh_rounded, onPressed: _restart, expand: false),
        ],
      );
    } else {
      final q = _questions[_index];
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (var k = 0; k < total; k++)
                Expanded(
                  child: AnimatedContainer(
                    duration: Motion.medium,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    height: 5,
                    decoration: BoxDecoration(
                      color: k <= _index ? d.primary : d.line,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          AnimatedSwitcher(
            duration: Motion.medium,
            switchInCurve: Motion.curve,
            child: Column(
              key: ValueKey(_index),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: IconBubble(q.icon, size: 60)),
                const SizedBox(height: 14),
                Text(q.prompt, textAlign: TextAlign.center, style: context.tt.headlineSmall),
                if (_aboutMe) ...[
                  const SizedBox(height: 8),
                  Center(child: Tag('$name answers', icon: Icons.screen_rotation_alt_rounded)),
                ],
                const SizedBox(height: 20),
                for (var o = 0; o < q.options.length; o++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _Option(
                      text: q.options[o],
                      state: _picked == null
                          ? 0
                          : o == q.answer
                          ? 1
                          : o == _picked
                          ? 2
                          : 3,
                      onTap: () => _pick(o),
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return GamePage(
      title: 'Know me',
      onNew: total < 3 ? null : _restart,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Segmented<bool>(
            options: [(false, 'About $name'), (true, 'About me')],
            value: _aboutMe,
            onChanged: (v) {
              _aboutMe = v;
              _restart();
            },
          ),
          const SizedBox(height: 22),
          body,
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.text, required this.state, required this.onTap});

  final String text;
  final int state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final color = state == 1
        ? d.ok
        : state == 2
        ? d.bad
        : null;
    return AnimatedOpacity(
      duration: Motion.fast,
      opacity: state == 3 ? 0.5 : 1,
      child: Glass(
        radius: 20,
        shadow: false,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        color: color?.withValues(alpha: d.dark ? 0.22 : 0.12),
        borderColor: color,
        onTap: onTap,
        child: Row(
          children: [
            Expanded(child: Text(text, style: context.tt.titleMedium)),
            if (color != null) Icon(state == 1 ? Icons.check_circle_rounded : Icons.cancel_rounded, color: color, size: 22),
          ],
        ),
      ),
    );
  }
}
