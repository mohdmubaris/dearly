import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/content.dart';
import '../../core/models.dart';
import '../../data/store.dart';
import '../../services/cloud.dart';
import '../../ui/anim.dart';
import '../../ui/kit.dart';
import '../../ui/style.dart';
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
    final facts = store.facts(aboutPartner: !aboutMe, category: entry.key).where((f) => f.text.trim().isNotEmpty && !(aboutMe && f.isPrivate)).toList()
      ..shuffle(r);
    if (facts.isEmpty) continue;
    final known = {for (final f in facts) f.text.trim().toLowerCase()};
    final decoys = (quizDecoys[entry.key] ?? const <String>[]).where((x) => !known.contains(x.toLowerCase())).toList();
    if (decoys.length < 3) continue;
    for (final f in facts.take(2)) {
      decoys.shuffle(r);
      final right = f.text.trim();
      final options = [right, ...decoys.take(3)]..shuffle(r);
      out.add(_Question(entry.value.replaceAll('{n}', name), options, options.indexOf(right), choiceOf(factCategories, entry.key).icon));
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

  Widget _empty(String name) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Panel(
      child: EmptyState(
        icon: Icons.psychology_rounded,
        title: _aboutMe ? 'Add a few of your own favourites first' : 'Add a few of $name\'s favourites first',
        message: _aboutMe
            ? 'The quiz is made from what is noted about you, like favourite dishes, colours, flowers and music. Add a few more to play.'
            : 'The quiz is made from what you note about $name, like favourite dishes, colours, flowers and music. Add a few more to play.',
        action: 'Add favourites',
        onAction: () => context.read<Nav>().go(Nav.partner),
      ),
    ),
  );

  Widget _result(String name) {
    final total = _questions.length;
    final percent = (_score / total * 100).round();
    final who = _aboutMe ? '$name knows you' : 'You know $name';
    return Panel(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      child: Column(
        children: [
          Ring(
            progress: _score / total,
            size: 150,
            stroke: 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('$_score of $total', maxLines: 1, style: context.tt.headlineMedium),
                  ),
                ),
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
          const SizedBox(height: 4),
          Text(
            _aboutMe ? 'Note down more about yourself to get new questions.' : 'Note down more about $name to get new questions.',
            textAlign: TextAlign.center,
            style: context.tt.bodySmall,
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: 'Play again', icon: Icons.refresh_rounded, onPressed: _restart, expand: false),
        ],
      ),
    );
  }

  Widget _question(String name) {
    final total = _questions.length;
    final q = _questions[_index];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Question ${_index + 1} of $total', style: context.tt.labelMedium?.copyWith(color: context.c.muted)),
        const SizedBox(height: 8),
        ProgressBar(value: (_index + 1) / total),
        const SizedBox(height: 18),
        AnimatedSwitcher(
          duration: Motion.off(context) ? Duration.zero : Motion.medium,
          switchInCurve: Motion.curve,
          child: Column(
            key: ValueKey(_index),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Panel(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                child: Column(
                  children: [
                    IconSquare(q.icon, size: 52),
                    const SizedBox(height: 14),
                    Text(q.prompt, textAlign: TextAlign.center, style: context.tt.titleLarge?.copyWith(fontSize: 20)),
                    if (_aboutMe) ...[const SizedBox(height: 10), TagLabel('$name answers', icon: Icons.screen_rotation_alt_rounded)],
                  ],
                ),
              ),
              const SizedBox(height: 14),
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

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final name = store.partnerFirst;
    final total = _questions.length;

    final Widget body;
    if (total < 3) {
      body = _empty(name);
    } else if (_index >= total) {
      body = _result(name);
    } else {
      body = _question(name);
    }

    return GamePage(
      title: 'Know me quiz',
      onNew: total < 3 ? null : _restart,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_aboutMe ? 'How well does $name know you?' : 'How well do you know $name?', textAlign: TextAlign.center, style: context.tt.headlineSmall),
          const SizedBox(height: 6),
          Text(
            _aboutMe
                ? 'Questions made from what is noted about you. Hand the phone to $name and see how many they get right.'
                : 'Questions made from what you have noted about $name. Pick the answer you think is right.',
            textAlign: TextAlign.center,
            style: context.tt.bodyMedium?.copyWith(color: context.c.muted),
          ),
          const SizedBox(height: 18),
          if (context.feature('aboutMe')) ...[
            Segments<bool>(
              items: [(false, 'About $name'), (true, 'About me')],
              value: _aboutMe,
              onChanged: (v) {
                _aboutMe = v;
                _restart();
              },
            ),
            const SizedBox(height: 20),
          ],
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
    final c = context.c;
    final color = state == 1
        ? c.ok
        : state == 2
        ? c.bad
        : null;
    final verdict = state == 1
        ? ', right answer'
        : state == 2
        ? ', wrong answer'
        : '';
    return Semantics(
      button: true,
      label: '$text$verdict',
      excludeSemantics: true,
      child: AnimatedOpacity(
        duration: Motion.fast,
        opacity: state == 3 ? 0.5 : 1,
        child: Pressable(
          onTap: onTap,
          radius: 16,
          haptic: false,
          child: AnimatedContainer(
            duration: Motion.fast,
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: color == null ? c.surface : c.tintOf(color),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color ?? c.line, width: color == null ? 1 : 1.6),
            ),
            child: Row(
              children: [
                Expanded(child: Text(text, style: context.tt.titleSmall?.copyWith(fontSize: 15.5))),
                if (color != null) ...[const SizedBox(width: 10), Icon(state == 1 ? Icons.check_circle_rounded : Icons.cancel_rounded, color: color, size: 22)],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
