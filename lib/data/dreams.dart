import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../core/dates.dart';
import '../core/models.dart';
import 'store.dart';

const goalCategories = [
  Choice('home', 'Home', Icons.cottage_rounded),
  Choice('money', 'Money', Icons.savings_rounded),
  Choice('travel', 'Travel', Icons.flight_rounded),
  Choice('health', 'Health', Icons.directions_run_rounded),
  Choice('together', 'Together', Icons.favorite_rounded),
  Choice('learn', 'Learn', Icons.school_rounded),
  Choice('other', 'Other', Icons.auto_awesome_rounded),
];

Choice goalCategory(String id) => goalCategories.firstWhere((c) => c.id == id, orElse: () => goalCategories.last);

const visionColors = <int>[0xFFFBDCE6, 0xFFFDE2D0, 0xFFFBEFC2, 0xFFD5F4DB, 0xFFDDF0FB, 0xFFEBDDFA];

String untilLabel(DateTime target) {
  final d = daysBetween(DateTime.now(), target);
  if (d < -1) return 'Target passed';
  if (d == -1) return 'Yesterday';
  if (d == 0) return 'Today';
  if (d == 1) return 'Tomorrow';
  if (d < 14) return 'in $d days';
  if (d < 60) return 'in ${(d / 7).round()} weeks';
  if (d < 365) return 'in ${(d / 30.44).round()} months';
  final years = (d / 365.25).round();
  return years <= 1 ? 'in a year' : 'in $years years';
}

@immutable
class GoalStep {
  const GoalStep(this.id, this.text, this.done);

  final String id;
  final String text;
  final bool done;

  GoalStep copy({String? text, bool? done}) => GoalStep(id, text ?? this.text, done ?? this.done);

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'done': done};
}

extension DreamStore on Store {
  List<Item> get goals {
    final open = all(Kind.goal).where((g) => !g.done).toList()
      ..sort((a, b) {
        final ta = a.t('target');
        final tb = b.t('target');
        if (ta != null && tb != null) {
          final byDate = ta.compareTo(tb);
          if (byDate != 0) return byDate;
        } else if (ta != null) {
          return -1;
        } else if (tb != null) {
          return 1;
        }
        return a.createdAt.compareTo(b.createdAt);
      });
    final finished = all(Kind.goal).where((g) => g.done).toList()..sort((a, b) => (b.t('doneAt') ?? b.updatedAt).compareTo(a.t('doneAt') ?? a.updatedAt));
    return [...open, ...finished];
  }

  List<Item> get openGoals => goals.where((g) => !g.done).toList();

  Item? get nextGoal {
    Item? passed;
    for (final g in openGoals) {
      final target = g.t('target');
      if (target == null) continue;
      if (!dayOf(target).isBefore(today)) return g;
      passed ??= g;
    }
    return passed;
  }

  List<GoalStep> stepsOf(Item goal) {
    final raw = goal.data['steps'];
    if (raw is! List) return const [];
    return [
      for (final (i, s) in raw.indexed)
        if (s is Map)
          GoalStep(
            s['id'] is String && (s['id'] as String).isNotEmpty ? s['id'] as String : 'step$i',
            s['text'] is String ? (s['text'] as String).trim() : '',
            s['done'] == true,
          ),
    ];
  }

  int stepsDone(Item goal) => stepsOf(goal).where((s) => s.done).length;

  double progress(Item goal) {
    final steps = stepsOf(goal);
    if (steps.isEmpty) return goal.done ? 1 : 0;
    return steps.where((s) => s.done).length / steps.length;
  }

  void _saveSteps(Item goal, List<GoalStep> steps) => update(goal, {
    'steps': [for (final s in steps) s.toJson()],
  });

  bool toggleStep(Item goal, String stepId) {
    final steps = [for (final s in stepsOf(goal)) s.id == stepId ? s.copy(done: !s.done) : s];
    _saveSteps(goal, steps);
    return !goal.done && steps.isNotEmpty && steps.every((s) => s.done);
  }

  void addStep(Item goal, String text) {
    final clean = text.trim();
    if (clean.isEmpty) return;
    _saveSteps(goal, [...stepsOf(goal), GoalStep(const Uuid().v4(), clean, false)]);
  }

  void renameStep(Item goal, String stepId, String text) {
    final clean = text.trim();
    if (clean.isEmpty) return;
    _saveSteps(goal, [for (final s in stepsOf(goal)) s.id == stepId ? s.copy(text: clean) : s]);
  }

  void removeStep(Item goal, String stepId) {
    _saveSteps(goal, [
      for (final s in stepsOf(goal))
        if (s.id != stepId) s,
    ]);
  }

  Item addGoal({required String title, String note = '', String category = 'other', DateTime? target, List<String> steps = const []}) => add(Kind.goal, {
    'title': title.trim(),
    if (note.trim().isNotEmpty) 'note': note.trim(),
    'category': category,
    'steps': [
      for (final s in steps)
        if (s.trim().isNotEmpty) GoalStep(const Uuid().v4(), s.trim(), false).toJson(),
    ],
    if (target != null) 'target': isoDay(target),
    'done': false,
  });

  void completeGoal(Item goal, {bool done = true}) => update(goal, {'done': done, 'doneAt': done ? DateTime.now().toIso8601String() : null});

  List<Alert> goalAlerts() {
    final now = DateTime.now();
    final out = <Alert>[];
    for (final g in all(Kind.goal)) {
      if (g.done) continue;
      final target = g.t('target');
      if (target == null) continue;
      final left = stepsOf(g).where((s) => !s.done).length;
      for (final before in const [7, 0]) {
        final at = DateTime(target.year, target.month, target.day - before, 9);
        if (!at.isAfter(now)) continue;
        final String title;
        final String body;
        if (before == 7) {
          title = 'One week to go: ${g.title}';
          body = left > 0
              ? '$left ${left == 1 ? 'step' : 'steps'} left. ${solo ? 'You can do this.' : 'You two can do this.'}'
              : 'Every step is ticked off. Ready to call it done?';
        } else {
          title = 'Target day: ${g.title}';
          body = left > 0
              ? 'See how far you got${solo ? '' : ' together'}, and pick a new date if you need one.'
              : 'Every step is ticked off. Mark it as done and celebrate.';
        }
        out.add(Alert('g:${g.id}:$before', title, body, at));
      }
    }
    out.sort((a, b) => a.at.compareTo(b.at));
    return out;
  }

  List<Item> get visionBoard => sorted(Kind.vision);

  List<Item> get visionPhotos => visionBoard.where((v) => v.s('photo').isNotEmpty).toList();

  int get bucketTotal => count(Kind.bucket);

  int get bucketDone => all(Kind.bucket).where((b) => b.done).length;

  Item? rememberBucket(Item item, {String line = '', String? photo}) {
    final clean = line.trim();
    Item? memory;
    if (photo != null && photo.isNotEmpty) {
      memory = add(Kind.moment, {
        'title': item.title,
        'text': clean,
        'photos': [photo],
        'date': isoDay(today),
      });
    }
    update(item, {'doneNote': clean.isEmpty ? null : clean, 'donePhoto': memory == null ? null : photo, 'memory': memory?.id});
    return memory;
  }
}

void seedDreams(Store store) {
  final now = DateTime.now();
  const p = Store.placeholderPartner;
  DateTime ago(int days) => DateTime(now.year, now.month, now.day - days, 12);
  DateTime ahead(int days) => DateTime(now.year, now.month, now.day + days);
  List<Map<String, dynamic>> steps(List<String> texts, int done) => [for (final (i, t) in texts.indexed) GoalStep(const Uuid().v4(), t, i < done).toJson()];

  store.add(Kind.goal, {
    'title': 'Save for the Japan trip',
    'note': 'Kyoto in cherry blossom season',
    'category': 'travel',
    'steps': steps(['Open a shared savings pot', 'Agree on a monthly amount', 'Save half of the budget', 'Book the flights', 'Book a ryokan in Kyoto'], 2),
    'target': isoDay(ahead(150)),
    'done': false,
  }, at: ago(70));
  store.add(
    Kind.goal,
    {
      'title': 'Move in together',
      'note': 'Same city, same sofa',
      'category': 'home',
      'steps': steps(['Decide which city', 'Line up job interviews', 'View flats on video calls', 'Give notice on both leases', 'Book the movers'], 1),
      'target': isoDay(ahead(290)),
      'done': false,
    },
    author: p,
    at: ago(120),
  );
  store.add(Kind.goal, {
    'title': 'Run a 10k together',
    'note': 'Two cities, one race day, one finish photo',
    'category': 'health',
    'steps': steps(['Run 3k without stopping', 'Run 5k every week', 'Sign up for the race', 'Race day'], 4),
    'target': isoDay(ago(40)),
    'done': true,
    'doneAt': ago(40).toIso8601String(),
  }, at: ago(160));

  void tile(String text, int color, int daysAgo, {bool tall = false, String? author}) =>
      store.add(Kind.vision, {'text': text, 'color': color, 'tall': tall}, author: author, at: ago(daysAgo));

  tile('A little home with a garden', visionColors[3], 1, tall: true, author: p);
  tile('Kyoto in spring', visionColors[0], 3);
  tile('Sunday pancakes, forever', visionColors[2], 6, author: p);
  tile('A dog called Biscuit', visionColors[1], 9, tall: true);
  tile('Northern lights from a glass cabin', visionColors[4], 14, author: p);
  tile('Same city, same sofa, every night', visionColors[5], 20);
}
