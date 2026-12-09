import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../data/dreams.dart';
import '../data/store.dart';
import '../services/media.dart';
import '../ui/anim.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import 'bucket.dart';

Future<void> openDreams(BuildContext context, {int tab = 0}) => open<void>(context, DreamsScreen(initialTab: tab));

class DreamsScreen extends StatefulWidget {
  const DreamsScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<DreamsScreen> createState() => _DreamsScreenState();
}

class _DreamsScreenState extends State<DreamsScreen> {
  late int _tab = widget.initialTab.clamp(0, 2);

  @override
  Widget build(BuildContext context) {
    final still = Motion.off(context);
    return AppPage(
      title: 'Dreams',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(pagePad, 0, pagePad, 16),
            child: FadeIn(child: _Header()),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(pagePad, 0, pagePad, 14),
            child: Segments<int>(items: const [(0, 'Bucket list'), (1, 'Goals'), (2, 'Vision board')], value: _tab, onChanged: (v) => setState(() => _tab = v)),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: still ? Duration.zero : Motion.medium,
              switchInCurve: Motion.curve,
              switchOutCurve: Curves.easeOut,
              layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, ?current]),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(begin: const Offset(0, 0.015), end: Offset.zero).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey(_tab),
                child: switch (_tab) {
                  1 => const _GoalsView(),
                  2 => const _VisionView(),
                  _ => const BucketView(),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final total = store.bucketTotal;
    final open = store.openGoals.length;
    final board = store.count(Kind.vision);
    final bits = [
      if (total > 0) '${store.bucketDone} of $total plans done',
      if (open > 0) '$open ${open == 1 ? 'goal' : 'goals'} on the go',
      if (board > 0) '$board on the board',
    ];
    final line = bits.isNotEmpty
        ? bits.join(' · ')
        : store.solo
        ? 'Big dreams, small steps, all in one place.'
        : 'Dream it up with ${store.partnerFirst}, one small step at a time.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Plans for the life you are building together.', style: Fonts.display(size: 30, color: c.ink, height: 1.05)),
        const SizedBox(height: 6),
        Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
      ],
    );
  }
}

class _Scroll extends StatelessWidget {
  const _Scroll({required this.children, this.fab});

  final List<Widget> children;
  final Widget? fab;

  @override
  Widget build(BuildContext context) {
    final gap = navGap(context);
    return Stack(
      children: [
        Positioned.fill(
          child: ListView(padding: EdgeInsets.fromLTRB(pagePad, 2, pagePad, gap + (fab == null ? 0 : 64)), children: children),
        ),
        if (fab != null) Positioned(right: pagePad, bottom: gap - 8, child: fab!),
      ],
    );
  }
}

String _cat(String id) => goalCategory(id).id;

Color _goalTone(Palette c, String category) => switch (_cat(category)) {
  'home' => Bold.orange,
  'money' => Bold.green,
  'travel' => Bold.blue,
  'health' => Bold.pink,
  'learn' => Bold.purple,
  'other' => Bold.yellow,
  _ => c.accent,
};

bool _together(String category) => _cat(category) == 'together';

LinearGradient _goalGradient(Palette c, String category) => _together(category) ? c.gradient : boldGradient(c, _goalTone(c, category));

Color _goalInk(Palette c, String category) => _together(category) ? c.onAccent : onTone(c, _goalTone(c, category));

Color _goalFill(Palette c, String category) => _together(category) ? c.accent : bold(c, _goalTone(c, category));

class _GoalIcon extends StatelessWidget {
  const _GoalIcon({required this.category});

  static const size = 46.0;

  final String category;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: _goalGradient(c, category),
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [
          BoxShadow(
            color: _goalTone(c, category).withValues(alpha: c.dark ? 0.2 : 0.3),
            blurRadius: size * 0.3,
            offset: const Offset(0, size * 0.08),
          ),
        ],
      ),
      child: Icon(goalCategory(category).icon, size: size * 0.5, color: _goalInk(c, category)),
    );
  }
}

class _GoalsView extends StatelessWidget {
  const _GoalsView();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final goals = store.goals;
    void add() => editGoal(context);
    if (goals.isEmpty) {
      return _Scroll(
        children: [
          EmptyState(
            icon: Icons.track_changes_rounded,
            title: 'Set your first goal',
            message: store.solo
                ? 'Saving for a trip, moving in, running a race. Break it into small steps and tick them off as you go.'
                : 'Saving for a trip, moving in, running a race. Break it into small steps and tick them off together. ${store.partnerFirst} can add steps too.',
            action: 'Add a goal',
            onAction: add,
          ),
        ],
      );
    }
    final open = goals.where((g) => !g.done).toList();
    final finished = goals.where((g) => g.done).toList();
    return _Scroll(
      fab: AddButton(label: 'Add a goal', onTap: add),
      children: [
        if (open.isEmpty)
          Panel(
            child: Row(
              children: [
                IconSquare(Icons.celebration_rounded, color: c.ok),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Every goal is done', style: context.tt.titleSmall),
                      Text('Time to dream up the next one.', style: context.tt.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        for (final (i, g) in open.indexed)
          Padding(
            key: ValueKey(g.id),
            padding: const EdgeInsets.only(bottom: 12),
            child: FadeIn(
              index: i,
              child: _GoalCard(goal: g),
            ),
          ),
        if (finished.isNotEmpty)
          Section(
            title: 'Done',
            subtitle: 'Things you made happen',
            top: open.isEmpty ? 26 : 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, g) in finished.indexed)
                  Padding(
                    key: ValueKey(g.id),
                    padding: const EdgeInsets.only(bottom: 12),
                    child: FadeIn(
                      index: open.length + i,
                      child: _GoalCard(goal: g),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.goal});

  final Item goal;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final c = context.c;
    final steps = store.stepsOf(goal);
    final doneSteps = steps.where((s) => s.done).length;
    final progress = store.progress(goal);
    final target = goal.t('target');
    final doneAt = goal.t('doneAt');
    final finished = goal.done;
    final note = goal.s('note');
    final late = target != null && daysBetween(DateTime.now(), target) < 0;
    final count = steps.isEmpty ? 'No steps yet' : '$doneSteps of ${steps.length} ${steps.length == 1 ? 'step' : 'steps'}';
    void view() => open(context, GoalPage(id: goal.id));
    return Semantics(
      button: true,
      label: [goal.title, count, if (finished) 'Done' else if (target != null) 'Target ${untilLabel(target)}'].join(', '),
      excludeSemantics: true,
      onTap: view,
      child: Panel(
        onTap: view,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _GoalIcon(category: goal.category),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(goal.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium),
                      if (note.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (finished)
                  TagLabel('Done', color: c.ok, icon: Icons.check_rounded)
                else if (target != null)
                  TagLabel(untilLabel(target), color: late ? c.warn : c.accent, icon: Icons.flag_rounded),
              ],
            ),
            const SizedBox(height: 16),
            ProgressBar(value: progress, color: finished ? c.ok : _goalFill(c, goal.category), height: 12),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(count, style: context.tt.labelMedium?.copyWith(color: c.muted)),
                ),
                Text(
                  finished && doneAt != null ? 'Done ${shortDate(doneAt)}' : '${(progress * 100).round()}%',
                  style: context.tt.labelMedium?.copyWith(color: finished ? c.ok : c.ink, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class GoalPage extends StatefulWidget {
  const GoalPage({super.key, required this.id});

  final String id;

  @override
  State<GoalPage> createState() => _GoalPageState();
}

class _GoalPageState extends State<GoalPage> {
  final _step = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _step.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _addStep(Item goal) {
    final text = _step.text.trim();
    if (text.isEmpty) return;
    context.read<Store>().addStep(goal, text);
    _step.clear();
    _focus.requestFocus();
    Haptic.light();
  }

  Future<void> _toggle(Item goal, GoalStep step) async {
    final store = context.read<Store>();
    final wait = Duration(milliseconds: Motion.off(context) ? 0 : 520);
    final allDone = store.toggleStep(goal, step.id);
    if (step.done) {
      Haptic.light();
    } else {
      Haptic.success();
    }
    if (!allDone) return;
    await Future<void>.delayed(wait);
    if (!mounted) return;
    final ok = await confirm(
      context,
      title: 'Mark the goal as done?',
      message: store.solo ? 'Every step is ticked off. Lovely work.' : 'Every step is ticked off. Lovely work, you two.',
      action: 'Mark as done',
      danger: false,
    );
    if (ok && mounted) _finish(goal);
  }

  void _finish(Item goal) {
    final store = context.read<Store>();
    store.completeGoal(goal);
    celebrateDream(context);
    toast(context, store.solo ? 'Goal done. You made it happen.' : 'Goal done. You two made it happen.');
  }

  Future<void> _edit(Item goal) async {
    final deleted = await editGoal(context, item: goal);
    if (deleted && mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final goal = store.find(widget.id);
    if (goal == null || goal.kind != Kind.goal) {
      return const AppPage(
        title: 'Goal',
        children: [EmptyState(icon: Icons.track_changes_rounded, title: 'This goal is not here any more', message: 'It may have been deleted.')],
      );
    }
    final steps = store.stepsOf(goal);
    final allDone = steps.isNotEmpty && steps.every((s) => s.done);
    final tone = _goalFill(c, goal.category);
    final author = store.nameOf(goal.author);
    final doneAt = goal.t('doneAt');
    return AppPage(
      title: 'Goal',
      actions: [RoundButton(icon: Icons.edit_outlined, tooltip: 'Edit goal', onTap: () => _edit(goal))],
      children: [
        FadeIn(child: _GoalHero(goal: goal)),
        Section(
          title: 'Steps',
          subtitle: steps.isEmpty ? 'Break it into small, doable steps' : 'Tap a step when it is done',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (steps.isNotEmpty) ...[
                RowGroup(
                  indent: 62,
                  children: [
                    for (final s in steps)
                      _StepRow(key: ValueKey(s.id), step: s, tone: tone, onToggle: () => _toggle(goal, s), onEdit: () => _editStep(context, goal, s)),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              _AddStep(controller: _step, focus: _focus, onAdd: () => _addStep(goal)),
            ],
          ),
        ),
        if (!goal.done && allDone) ...[
          const SizedBox(height: 22),
          PrimaryButton(label: 'Mark the goal as done', icon: Icons.celebration_rounded, onPressed: () => _finish(goal)),
        ],
        if (!goal.done && steps.isEmpty) ...[
          const SizedBox(height: 22),
          SecondaryButton(label: 'Mark as done', icon: Icons.check_rounded, onPressed: () => _finish(goal)),
        ],
        if (goal.done) ...[
          const SizedBox(height: 22),
          Panel(
            color: c.tintOf(c.ok),
            borderColor: c.ok.withValues(alpha: 0.25),
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              children: [
                IconSquare(Icons.celebration_rounded, color: c.ok),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('You did it', style: context.tt.titleSmall),
                      Text(doneAt == null ? 'Done' : 'Done on ${longDate(doneAt)}', style: context.tt.bodySmall),
                    ],
                  ),
                ),
                QuietButton(label: 'Reopen', onPressed: () => store.completeGoal(goal, done: false)),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        Row(
          children: [
            PersonAvatar(me: store.isMine(goal), size: 28),
            const SizedBox(width: 10),
            Expanded(child: Text(store.solo ? 'Added by $author' : 'Added by $author. You can both tick steps off.', style: context.tt.bodySmall)),
          ],
        ),
      ],
    );
  }
}

class _GoalHero extends StatelessWidget {
  const _GoalHero({required this.goal});

  final Item goal;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final c = context.c;
    final ink = _goalInk(c, goal.category);
    final steps = store.stepsOf(goal);
    final done = steps.where((s) => s.done).length;
    final progress = store.progress(goal);
    final target = goal.t('target');
    final note = goal.s('note');
    final category = goalCategory(goal.category);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 18, 20),
      decoration: BoxDecoration(
        gradient: _goalGradient(c, goal.category),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: _goalTone(c, goal.category).withValues(alpha: c.dark ? 0.18 : 0.3),
            blurRadius: 30,
            offset: const Offset(0, 14),
            spreadRadius: -10,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: ink.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(15)),
                child: Icon(category.icon, color: ink, size: 23),
              ),
              const Spacer(),
              Semantics(
                label: '${(progress * 100).round()} percent done',
                excludeSemantics: true,
                child: Ring(
                  progress: progress,
                  size: 68,
                  stroke: 7,
                  color: ink,
                  track: ink.withValues(alpha: 0.2),
                  child: Text(
                    '${(progress * 100).round()}%',
                    style: context.tt.labelLarge?.copyWith(color: ink, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(goal.title, style: context.tt.headlineSmall?.copyWith(color: ink)),
          if (note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(note, style: context.tt.bodyMedium?.copyWith(color: ink.withValues(alpha: 0.8))),
            ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _HeroChip(icon: category.icon, label: category.label, ink: ink),
              _HeroChip(icon: Icons.checklist_rounded, label: steps.isEmpty ? 'No steps yet' : '$done of ${steps.length} steps', ink: ink),
              if (target != null)
                _HeroChip(icon: Icons.flag_rounded, label: goal.done ? longDate(target) : '${longDate(target)} · ${untilLabel(target)}', ink: ink),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.icon, required this.label, required this.ink});

  final IconData icon;
  final String label;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(color: ink.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: ink),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.tt.labelMedium?.copyWith(color: ink),
          ),
        ),
      ],
    ),
  );
}

class _StepRow extends StatelessWidget {
  const _StepRow({super.key, required this.step, required this.tone, required this.onToggle, required this.onEdit});

  final GoalStep step;
  final Color tone;
  final VoidCallback onToggle;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final base = context.tt.titleSmall ?? const TextStyle();
    return Semantics(
      button: true,
      checked: step.done,
      label: step.text,
      hint: step.done ? 'Tap to untick' : 'Tap to tick off',
      onLongPressHint: 'Edit step',
      excludeSemantics: true,
      onTap: onToggle,
      onLongPress: onEdit,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onToggle,
          onLongPress: onEdit,
          highlightColor: c.ink.withValues(alpha: 0.04),
          splashFactory: NoSplash.splashFactory,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
            child: Row(
              children: [
                _StepCheck(done: step.done, tone: tone),
                const SizedBox(width: 10),
                Expanded(
                  child: AnimatedDefaultTextStyle(
                    duration: Motion.medium,
                    curve: Motion.curve,
                    style: base.copyWith(
                      color: step.done ? c.muted : c.ink,
                      decoration: step.done ? TextDecoration.lineThrough : TextDecoration.none,
                      decorationColor: c.muted,
                      decorationThickness: 2,
                    ),
                    child: Text(step.text),
                  ),
                ),
                RoundButton(icon: Icons.more_horiz_rounded, tooltip: 'Edit step', size: 40, plain: true, color: c.faint, onTap: onEdit),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StepCheck extends StatefulWidget {
  const _StepCheck({required this.done, required this.tone});

  final bool done;
  final Color tone;

  @override
  State<_StepCheck> createState() => _StepCheckState();
}

class _StepCheckState extends State<_StepCheck> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 640), value: 1);

  @override
  void didUpdateWidget(_StepCheck old) {
    super.didUpdateWidget(old);
    if (!old.done && widget.done && !Motion.off(context)) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tone = widget.tone;
    return SizedBox(
      width: 44,
      height: 44,
      child: AnimatedBuilder(
        animation: _pop,
        builder: (context, _) {
          final t = _pop.value;
          final active = widget.done && t < 1;
          final bounce = active ? 1 + 0.3 * math.sin(math.pi * math.min(1.0, t * 1.7)) * (1 - t) : 1.0;
          final tick = active ? Curves.elasticOut.transform(math.min(1.0, t * 1.25)) : 1.0;
          return CustomPaint(
            painter: active ? _Sparks(t: t, color: tone) : null,
            child: Center(
              child: Transform.scale(
                scale: bounce,
                child: AnimatedContainer(
                  duration: Motion.fast,
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.done ? tone : Colors.transparent,
                    border: Border.all(color: widget.done ? tone : c.faint, width: 2),
                  ),
                  child: widget.done
                      ? Transform.scale(
                          scale: tick,
                          child: Icon(Icons.check_rounded, size: 18, color: onBold(tone)),
                        )
                      : null,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Sparks extends CustomPainter {
  _Sparks({required this.t, required this.color});

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final fade = (1 - t).clamp(0.0, 1.0);
    final spread = Curves.easeOutCubic.transform(t);
    canvas.drawCircle(
      centre,
      14 + 11 * spread,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * fade
        ..color = color.withValues(alpha: 0.5 * fade),
    );
    final dot = Paint()..color = color.withValues(alpha: fade);
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3 - math.pi / 2;
      final r = 16 + 12 * spread;
      canvas.drawCircle(centre + Offset(math.cos(a), math.sin(a)) * r, 2.6 * fade, dot);
    }
  }

  @override
  bool shouldRepaint(_Sparks old) => old.t != t || old.color != color;
}

class _AddStep extends StatelessWidget {
  const _AddStep({required this.controller, required this.focus, required this.onAdd});

  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: TextField(
          controller: controller,
          focusNode: focus,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => onAdd(),
          style: context.tt.bodyLarge?.copyWith(fontSize: 15.5),
          decoration: const InputDecoration(hintText: 'Add a step', prefixIcon: Icon(Icons.add_task_rounded, size: 20)),
        ),
      ),
      const SizedBox(width: 10),
      RoundButton(icon: Icons.add_rounded, tooltip: 'Add step', filled: true, size: 50, onTap: onAdd),
    ],
  );
}

Future<void> _editStep(BuildContext context, Item goal, GoalStep step) => showSheet<void>(
  context,
  title: 'Edit step',
  builder: (_) => _StepForm(goal: goal, step: step),
);

class _StepForm extends StatefulWidget {
  const _StepForm({required this.goal, required this.step});

  final Item goal;
  final GoalStep step;

  @override
  State<_StepForm> createState() => _StepFormState();
}

class _StepFormState extends State<_StepForm> {
  late final _text = TextEditingController(text: widget.step.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Item _goal(Store store) => store.find(widget.goal.id) ?? widget.goal;

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) {
      toast(context, 'Write the step first');
      return;
    }
    final store = context.read<Store>();
    store.renameStep(_goal(store), widget.step.id, text);
    Haptic.success();
    Navigator.of(context).pop();
  }

  void _delete() {
    final store = context.read<Store>();
    final goal = _goal(store);
    final before = store.stepsOf(goal);
    store.removeStep(goal, widget.step.id);
    Navigator.of(context).pop();
    toast(
      context,
      'Step removed',
      action: 'Undo',
      onAction: () => store.update(store.find(goal.id) ?? goal, {
        'steps': [for (final s in before) s.toJson()],
      }),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      InputField(controller: _text, label: 'Step', icon: Icons.checklist_rounded, autofocus: true, onSubmitted: (_) => _save()),
      FormActions(label: 'Save step', onSave: _save, onDelete: _delete),
    ],
  );
}

Future<bool> editGoal(BuildContext context, {Item? item}) async {
  final store = context.read<Store>();
  final deleted = await showSheet<bool>(
    context,
    title: item == null ? 'Add a goal' : 'Edit goal',
    subtitle: store.solo ? 'Only you can see this.' : 'Shared with ${store.partnerFirst}.',
    builder: (_) => _GoalForm(item: item),
  );
  return deleted == true;
}

class _GoalForm extends StatefulWidget {
  const _GoalForm({this.item});

  final Item? item;

  @override
  State<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<_GoalForm> {
  late final _title = TextEditingController(text: widget.item?.title ?? '');
  late final _note = TextEditingController(text: widget.item?.s('note') ?? '');
  final _steps = TextEditingController();
  late String _category = goalCategory(widget.item?.category ?? 'together').id;
  late DateTime? _target = widget.item?.t('target');

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _steps.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      toast(context, 'Give your goal a name');
      return;
    }
    final store = context.read<Store>();
    final note = _note.text.trim();
    final original = widget.item;
    if (original == null) {
      store.addGoal(title: title, note: note, category: _category, target: _target, steps: _steps.text.split('\n'));
    } else {
      store.update(store.find(original.id) ?? original, {
        'title': title,
        'note': note.isEmpty ? null : note,
        'category': _category,
        'target': _target == null ? null : isoDay(_target!),
      });
    }
    Haptic.success();
    Navigator.of(context).pop(false);
  }

  Future<void> _delete() async {
    final store = context.read<Store>();
    final item = widget.item!;
    final ok = await confirm(
      context,
      title: 'Delete this goal?',
      message: store.solo ? 'Its steps go with it.' : 'Its steps go with it, for both of you.',
      action: 'Delete',
    );
    if (!ok || !mounted) return;
    store.remove(item);
    Navigator.of(context).pop(true);
    toast(context, 'Goal deleted', action: 'Undo', onAction: () => store.restore(item));
  }

  Future<void> _pickTarget() async {
    final now = DateTime.now();
    final target = _target;
    final first = target != null && target.isBefore(now) ? target : now;
    final picked = await pickDate(context, initial: target ?? now.add(const Duration(days: 90)), first: first);
    if (picked != null && mounted) setState(() => _target = picked);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InputField(controller: _title, label: 'What is the goal?', hint: 'Save for our first home', icon: Icons.track_changes_rounded, autofocus: item == null),
        const FieldLabel('Category'),
        ChoicePills(choices: goalCategories, value: _category, onChanged: (v) => setState(() => _category = v)),
        const FieldLabel('Target date', help: 'We remind you a week before and on the day.'),
        PickRow(
          icon: Icons.flag_outlined,
          label: 'Target',
          value: _target == null ? 'No date yet' : longDate(_target!),
          onClear: _target == null ? null : () => setState(() => _target = null),
          onTap: _pickTarget,
        ),
        const SizedBox(height: 18),
        InputField(controller: _note, label: 'Why it matters', hint: 'Optional', icon: Icons.notes_rounded, maxLines: 3, minLines: 1),
        if (item == null) ...[
          const SizedBox(height: 18),
          InputField(
            controller: _steps,
            label: 'First steps',
            hint: 'Open a savings pot\nPick the dates\nBook the flights',
            help: 'One step per line. You can add more later.',
            icon: Icons.checklist_rounded,
            maxLines: 6,
            minLines: 3,
          ),
        ],
        FormActions(label: item == null ? 'Add goal' : 'Save changes', onSave: _save, onDelete: item == null ? null : _delete),
      ],
    );
  }
}

double _tileHeight(Item item) {
  final tall = item.b('tall');
  if (item.s('photo').isNotEmpty) return tall ? 280 : 200;
  return tall ? 240 : 176;
}

class _VisionView extends StatelessWidget {
  const _VisionView();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final tiles = store.visionBoard;
    void add() => editVision(context);
    if (tiles.isEmpty) {
      return _Scroll(
        children: [
          EmptyState(
            icon: Icons.dashboard_customize_outlined,
            title: 'Picture the life you want',
            message: store.solo
                ? 'Pin photos and little notes about the home, trips and everyday moments you dream of.'
                : 'Pin photos and little notes about the home, trips and everyday moments you dream of. ${store.partnerFirst} can pin things too.',
            action: 'Add to the board',
            onAction: add,
          ),
        ],
      );
    }
    return _Scroll(
      fab: AddButton(label: 'Add to the board', onTap: add),
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 12),
          child: Text(
            store.solo ? 'Tap a tile to see it bigger. Long-press to edit.' : 'Pinned by you and ${store.partnerFirst}. Long-press a tile to edit it.',
            style: context.tt.bodySmall,
          ),
        ),
        Bento(
          items: [
            for (final (i, t) in tiles.indexed)
              (
                _tileHeight(t),
                FadeIn(
                  key: ValueKey(t.id),
                  index: i,
                  offset: 22,
                  child: _Float(
                    index: i,
                    child: _VisionTile(item: t),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Float extends StatelessWidget {
  const _Float({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (Motion.off(context)) return child;
    final phase = index * 0.37;
    return Looping(
      duration: Duration(milliseconds: 5600 + (index % 5) * 700),
      child: RepaintBoundary(child: child),
      builder: (context, t, child) => Transform.translate(offset: Offset(0, math.sin((t + phase) * 2 * math.pi) * 3.5), child: child),
    );
  }
}

class _VisionTile extends StatelessWidget {
  const _VisionTile({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final photo = item.s('photo');
    final text = item.text;
    final what = photo.isEmpty ? 'Note: $text' : (text.isEmpty ? 'Photo' : 'Photo: $text');
    void view() => open(context, _VisionPage(id: item.id));
    void actions() {
      Haptic.light();
      _visionActions(context, item);
    }

    return Semantics(
      button: true,
      label: store.solo ? what : '$what. Pinned by ${store.nameOf(item.author)}',
      onLongPressHint: 'Edit or delete',
      excludeSemantics: true,
      onTap: view,
      onLongPress: actions,
      child: GestureDetector(
        onSecondaryTap: actions,
        child: Pressable(
          radius: 24,
          onTap: view,
          onLongPress: actions,
          child: photo.isEmpty
              ? _NoteFace(text: text, color: item.i('color', visionColors.first), author: item.author, largest: item.b('tall') ? 34 : 30, quote: item.b('tall'))
              : _PhotoFace(id: item.id, photo: photo, caption: text, author: item.author),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.author});

  final String author;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.85), shape: BoxShape.circle),
      child: PersonAvatar(me: author == store.me, size: 26),
    );
  }
}

class _PhotoFace extends StatelessWidget {
  const _PhotoFace({required this.id, required this.photo, required this.caption, required this.author});

  final String id;
  final String photo;
  final String caption;
  final String author;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final c = context.c;
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), boxShadow: c.lift),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _Parallax(
              child: Hero(tag: 'vision-$id', child: Photo(photo)),
            ),
            if (caption.isNotEmpty) ...[
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x9A000000)],
                    stops: [0.42, 1],
                  ),
                ),
              ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 12,
                child: Text(
                  caption,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.titleSmall?.copyWith(
                    color: Colors.white,
                    fontSize: 15,
                    height: 1.25,
                    shadows: const [Shadow(color: Color(0x55000000), blurRadius: 8)],
                  ),
                ),
              ),
            ],
            if (!store.solo) Positioned(top: 10, right: 10, child: _Badge(author: author)),
          ],
        ),
      ),
    );
  }
}

double _fitSize(BuildContext context, String text, BoxConstraints box, double largest) {
  final scaler = MediaQuery.textScalerOf(context);
  for (var size = largest; size > 17; size -= 2) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: Fonts.display(size: size, height: 1.06),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: box.maxWidth);
    final fits = painter.height <= box.maxHeight;
    painter.dispose();
    if (fits) return size;
  }
  return 17;
}

class _NoteFace extends StatelessWidget {
  const _NoteFace({required this.text, required this.color, required this.author, this.largest = 30, this.quote = false, this.dim = false, this.footer = true});

  final String text;
  final int color;
  final String author;
  final double largest;
  final bool quote;
  final bool dim;
  final bool footer;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final c = context.c;
    final tone = Color(color);
    final shadow = HSLColor.fromColor(tone).withLightness(0.6).toColor();
    return Container(
      decoration: BoxDecoration(
        color: pastel(c, tone),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: c.dark ? Colors.white.withValues(alpha: 0.06) : Colors.white.withValues(alpha: 0.8), width: 1.5),
        boxShadow: c.dark ? null : [BoxShadow(color: shadow.withValues(alpha: 0.3), blurRadius: 26, offset: const Offset(0, 12), spreadRadius: -10)],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: CustomPaint(
          painter: Doodle(
            seed: text.hashCode.abs(),
            color: c.ink.withValues(alpha: c.dark ? 0.05 : 0.045),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (quote) ...[Icon(Icons.format_quote_rounded, size: 24, color: c.ink.withValues(alpha: 0.28)), const SizedBox(height: 2)],
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final size = _fitSize(context, text, box, largest);
                      final lines = math.max(1, (box.maxHeight / (size * 1.12)).floor());
                      return Text(
                        text,
                        maxLines: lines,
                        overflow: TextOverflow.ellipsis,
                        style: Fonts.display(size: size, color: dim ? c.faint : c.ink, height: 1.06),
                      );
                    },
                  ),
                ),
                if (footer && !store.solo) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      PersonAvatar(me: author == store.me, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          store.nameOf(author),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tt.labelSmall?.copyWith(color: c.ink.withValues(alpha: 0.6)),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Parallax extends StatelessWidget {
  const _Parallax({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null || Motion.off(context)) return child;
    return Flow(
      delegate: _ParallaxDelegate(scrollable: scrollable, item: context),
      children: [child],
    );
  }
}

class _ParallaxDelegate extends FlowDelegate {
  _ParallaxDelegate({required this.scrollable, required this.item}) : super(repaint: scrollable.position);

  final ScrollableState scrollable;
  final BuildContext item;

  static const _extra = 0.24;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: constraints.maxWidth, height: constraints.maxHeight * (1 + _extra));

  @override
  void paintChildren(FlowPaintingContext context) {
    var fraction = 0.5;
    final view = scrollable.context.findRenderObject();
    final box = item.findRenderObject();
    if (view is RenderBox && box is RenderBox && view.hasSize && box.hasSize && box.attached && view.attached) {
      final centre = box.localToGlobal(box.size.center(Offset.zero), ancestor: view);
      final viewport = scrollable.position.viewportDimension;
      if (viewport > 0) fraction = (centre.dy / viewport).clamp(0.0, 1.0);
    }
    final child = context.getChildSize(0);
    final overflow = child == null ? 0.0 : child.height - context.size.height;
    context.paintChild(0, transform: Matrix4.translationValues(0, -overflow * fraction, 0));
  }

  @override
  bool shouldRepaint(_ParallaxDelegate old) => old.scrollable != scrollable || old.item != item;
}

class _VisionPage extends StatelessWidget {
  const _VisionPage({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final item = store.find(id);
    if (item == null || item.kind != Kind.vision) {
      return const AppPage(
        title: 'Vision board',
        children: [EmptyState(icon: Icons.dashboard_customize_outlined, title: 'This is not on the board any more', message: 'It may have been removed.')],
      );
    }
    final photo = item.s('photo');
    return AppPage(
      title: 'Vision board',
      actions: [
        RoundButton(
          icon: Icons.edit_outlined,
          tooltip: 'Edit',
          onTap: () async {
            if (await editVision(context, item: item) && context.mounted) Navigator.of(context).maybePop();
          },
        ),
        RoundButton(
          icon: Icons.delete_outline_rounded,
          tooltip: 'Delete',
          onTap: () async {
            if (await _deleteVision(context, item) && context.mounted) Navigator.of(context).maybePop();
          },
        ),
      ],
      children: [
        if (photo.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: AspectRatio(
              aspectRatio: 4 / 5,
              child: Hero(tag: 'vision-${item.id}', child: Photo(photo)),
            ),
          ),
          if (item.text.isNotEmpty) ...[
            const SizedBox(height: 18),
            FadeIn(
              child: Text(item.text, style: Fonts.display(size: 34, color: c.ink, height: 1.1)),
            ),
          ],
        ] else
          FadeIn(
            offset: 18,
            child: AspectRatio(
              aspectRatio: 1,
              child: _NoteFace(text: item.text, color: item.i('color', visionColors.first), author: item.author, largest: 52, quote: true, footer: false),
            ),
          ),
        const SizedBox(height: 20),
        Row(
          children: [
            PersonAvatar(me: store.isMine(item), size: 28),
            const SizedBox(width: 10),
            Expanded(child: Text('Pinned by ${store.nameOf(item.author)} on ${longDate(item.createdAt)}', style: context.tt.bodySmall)),
          ],
        ),
      ],
    );
  }
}

Future<void> _visionActions(BuildContext context, Item item) async {
  final store = context.read<Store>();
  final choice = await showSheet<String>(
    context,
    title: item.s('photo').isEmpty ? 'Note on the board' : 'Photo on the board',
    subtitle: store.solo ? null : 'Pinned by ${store.nameOf(item.author)}',
    builder: (sheet) => RowGroup(
      children: [
        RowItem(icon: Icons.edit_outlined, title: 'Edit', onTap: () => Navigator.of(sheet).pop('edit')),
        RowItem(icon: Icons.delete_outline_rounded, title: 'Delete', danger: true, onTap: () => Navigator.of(sheet).pop('delete')),
      ],
    ),
  );
  if (!context.mounted) return;
  if (choice == 'edit') {
    await editVision(context, item: item);
  } else if (choice == 'delete') {
    await _deleteVision(context, item);
  }
}

Future<bool> _deleteVision(BuildContext context, Item item) async {
  final store = context.read<Store>();
  final ok = await confirm(
    context,
    title: 'Delete this from the board?',
    message: store.solo ? 'You can undo it straight after.' : 'It goes for both of you. You can undo it straight after.',
    action: 'Delete',
  );
  if (!ok || !context.mounted) return false;
  store.remove(item);
  Haptic.light();
  toast(context, 'Removed from the board', action: 'Undo', onAction: () => store.restore(item));
  return true;
}

Future<bool> editVision(BuildContext context, {Item? item}) async {
  final store = context.read<Store>();
  final deleted = await showSheet<bool>(
    context,
    title: item == null ? 'Add to the board' : 'Edit',
    subtitle: store.solo ? 'Only you can see this.' : 'Shared with ${store.partnerFirst}.',
    builder: (_) => _VisionForm(item: item),
  );
  return deleted == true;
}

class _VisionForm extends StatefulWidget {
  const _VisionForm({this.item});

  final Item? item;

  @override
  State<_VisionForm> createState() => _VisionFormState();
}

class _VisionFormState extends State<_VisionForm> {
  late final _text = TextEditingController(text: widget.item?.text ?? '');
  late bool _isPhoto = widget.item == null || widget.item!.s('photo').isNotEmpty;
  late String? _photo = (widget.item?.s('photo') ?? '').isEmpty ? null : widget.item!.s('photo');
  late bool _tall = widget.item?.b('tall') ?? false;
  late int _color;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    final count = context.read<Store>().count(Kind.vision);
    _color = widget.item?.i('color', visionColors.first) ?? visionColors[count % visionColors.length];
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick({bool camera = false}) async {
    setState(() => _picking = true);
    final ids = await context.read<Media>().pick(single: true, camera: camera);
    if (!mounted) return;
    setState(() {
      _picking = false;
      if (ids.isNotEmpty) _photo = ids.first;
    });
  }

  void _save() {
    final store = context.read<Store>();
    final text = _text.text.trim();
    if (_isPhoto && _photo == null) {
      toast(context, 'Choose a photo first');
      return;
    }
    if (!_isPhoto && text.isEmpty) {
      toast(context, 'Write a few words first');
      return;
    }
    final data = <String, dynamic>{'photo': _isPhoto ? _photo : null, 'text': text, 'color': _isPhoto ? null : _color, 'tall': _tall};
    final original = widget.item;
    if (original == null) {
      store.add(Kind.vision, data..removeWhere((_, v) => v == null));
      Celebrate.hearts(context, count: 10, icon: Icons.auto_awesome_rounded);
    } else {
      store.update(store.find(original.id) ?? original, data);
    }
    Haptic.success();
    Navigator.of(context).pop(false);
  }

  Future<void> _delete() async {
    final removed = await _deleteVision(context, widget.item!);
    if (removed && mounted) Navigator.of(context).pop(true);
  }

  Widget _photoFields(BuildContext context) {
    final media = context.read<Media>();
    final photo = _photo;
    return Column(
      key: const ValueKey('photo'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: Motion.medium,
          curve: Motion.curve,
          height: _tall ? 260 : 190,
          child: photo == null
              ? PhotoPickBox(
                  busy: _picking,
                  label: 'Choose a photo',
                  hint: 'A place, a home, a feeling',
                  onPick: _picking ? null : _pick,
                  onCamera: media.hasCamera && !_picking ? () => _pick(camera: true) : null,
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Photo(photo, radius: 20),
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: SecondaryButton(
                        label: 'Change',
                        icon: Icons.photo_library_outlined,
                        expand: false,
                        height: 40,
                        onPressed: _picking ? null : _pick,
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 18),
        InputField(controller: _text, label: 'Caption', hint: 'Our first place with a garden', icon: Icons.short_text_rounded, maxLines: 2, minLines: 1),
      ],
    );
  }

  Widget _noteFields(BuildContext context) {
    final store = context.read<Store>();
    final c = context.c;
    final text = _text.text.trim();
    return Column(
      key: const ValueKey('note'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: Motion.medium,
          curve: Motion.curve,
          height: _tall ? 220 : 160,
          child: _NoteFace(
            text: text.isEmpty ? 'A little home with a garden' : text,
            color: _color,
            author: store.me,
            largest: _tall ? 34 : 30,
            quote: _tall,
            dim: text.isEmpty,
            footer: false,
          ),
        ),
        const SizedBox(height: 18),
        InputField(
          controller: _text,
          label: 'Your dream',
          hint: 'Japan in spring',
          icon: Icons.auto_awesome_outlined,
          maxLines: 3,
          minLines: 1,
          onChanged: (_) => setState(() {}),
        ),
        const FieldLabel('Colour'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final (i, v) in visionColors.indexed)
              Semantics(
                button: true,
                selected: _color == v,
                label: 'Colour ${i + 1}',
                excludeSemantics: true,
                child: Pressable(
                  radius: 99,
                  onTap: () => setState(() => _color = v),
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Swatch(pastel(c, Color(v)).toARGB32(), size: 38, selected: _color == v),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (item == null) ...[
          Segments<bool>(items: const [(true, 'Photo'), (false, 'Note')], value: _isPhoto, onChanged: (v) => setState(() => _isPhoto = v)),
          const SizedBox(height: 18),
        ],
        AnimatedSwitcher(
          duration: Motion.off(context) ? Duration.zero : Motion.medium,
          switchInCurve: Motion.curve,
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
          child: _isPhoto ? _photoFields(context) : _noteFields(context),
        ),
        const SizedBox(height: 18),
        RowGroup(
          children: [
            ToggleRow(
              icon: Icons.height_rounded,
              title: 'Make it tall',
              subtitle: 'Takes more room on the board',
              value: _tall,
              onChanged: (v) => setState(() => _tall = v),
            ),
          ],
        ),
        FormActions(label: item == null ? 'Pin to the board' : 'Save changes', onSave: _save, onDelete: item == null ? null : _delete),
      ],
    );
  }
}

class DreamsCard extends StatelessWidget {
  const DreamsCard({super.key});

  static String _next(DateTime target) {
    final when = untilLabel(target);
    if (when.startsWith('in ')) return 'Next one $when';
    if (when == 'Today') return 'One is due today';
    if (when == 'Tomorrow') return 'One is due tomorrow';
    return 'One is past its date';
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final total = store.bucketTotal;
    final done = store.bucketDone;
    final goals = store.openGoals;
    final target = store.nextGoal?.t('target');
    final board = store.visionBoard;
    final photos = board.where((v) => v.s('photo').isNotEmpty).toList();
    final empty = total == 0 && store.count(Kind.goal) == 0 && board.isEmpty;
    final cover = photos.isEmpty ? null : photos.first.s('photo');
    final bucketValue = total == 0 ? '0' : '$done of $total';
    final goalLabel = goals.length == 1 ? 'goal in progress' : 'goals in progress';
    final boardValue = '${photos.isNotEmpty ? photos.length : board.length}';
    final boardLabel = photos.isNotEmpty ? (photos.length == 1 ? 'vision photo' : 'vision photos') : 'on the vision board';
    void go() => openDreams(context);
    const gap = SizedBox(width: 10);

    return Semantics(
      button: true,
      label: empty
          ? 'Dreams. Plan a bucket list, goals and a vision board together'
          : 'Dreams. $bucketValue bucket list plans done, ${goals.length} $goalLabel, $boardValue $boardLabel',
      excludeSemantics: true,
      onTap: go,
      child: Pressable(
        radius: 28,
        onTap: go,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: c.glass,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: c.edge),
            boxShadow: c.lift,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 136,
                child: _Cover(photo: cover, empty: empty),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: empty
                    ? Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Add a bucket list plan, a goal or a picture of the life you want.',
                              style: context.tt.bodyMedium?.copyWith(color: c.muted),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Icon(Icons.add_circle_rounded, color: c.accent, size: 30),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _Mini(icon: Icons.flag_rounded, value: bucketValue, label: 'bucket list done'),
                          ),
                          gap,
                          Expanded(
                            child: _Mini(
                              icon: Icons.track_changes_rounded,
                              value: '${goals.length}',
                              label: goalLabel,
                              foot: target == null ? null : _next(target),
                            ),
                          ),
                          gap,
                          Expanded(
                            child: _Mini(icon: Icons.photo_library_outlined, value: boardValue, label: boardLabel),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.icon, required this.value, required this.label, this.foot});

  final IconData icon;
  final String value;
  final String label;
  final String? foot;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: c.tint, shape: BoxShape.circle),
          child: Icon(icon, size: 17, color: c.accent),
        ),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, maxLines: 1, style: context.tt.titleLarge?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5, height: 1.1)),
        ),
        const SizedBox(height: 2),
        Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall?.copyWith(height: 1.3)),
        if (foot != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              foot!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.tt.labelSmall?.copyWith(color: c.accent),
            ),
          ),
      ],
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.photo, required this.empty});

  final String? photo;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final image = photo;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (image != null) ...[
          Photo(image),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x14000000), Color(0x99000000)]),
            ),
          ),
        ] else
          const _DreamArt(),
        Positioned(
          left: 18,
          right: 64,
          bottom: 14,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Dreams', style: Fonts.display(size: 42, color: Colors.white, height: 1)),
              const SizedBox(height: 4),
              Text(
                empty ? 'Plan the life you want, together' : 'Bucket list, goals and vision board',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tt.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        Positioned(
          top: 14,
          right: 14,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.4),
            ),
            child: const Icon(Icons.arrow_outward_rounded, size: 18, color: Colors.white),
          ),
        ),
      ],
    );
  }
}

class _DreamArt extends StatelessWidget {
  const _DreamArt();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Looping(
      duration: const Duration(seconds: 14),
      builder: (context, t, _) => CustomPaint(
        painter: _DreamPainter(t: t, from: c.accent, to: c.glow),
      ),
    );
  }
}

class _DreamPainter extends CustomPainter {
  _DreamPainter({required this.t, required this.from, required this.to});

  final double t;
  final Color from;
  final Color to;

  void _sparkle(Canvas canvas, Offset at, double r, Paint paint) {
    final path = Path()
      ..moveTo(at.dx, at.dy - r)
      ..quadraticBezierTo(at.dx, at.dy, at.dx + r, at.dy)
      ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + r)
      ..quadraticBezierTo(at.dx, at.dy, at.dx - r, at.dy)
      ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final full = Offset.zero & size;
    final a = t * 2 * math.pi;
    canvas.drawRect(full, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [from, to]).createShader(full));

    void glow(double x, double y, double r, double phase, double alpha) {
      final centre = Offset(w * x + math.cos(a + phase) * 6, h * y + math.sin(a + phase) * 7);
      final rect = Rect.fromCircle(center: centre, radius: r);
      canvas.drawCircle(
        centre,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: alpha),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(rect),
      );
    }

    glow(0.84, 0.22, h * 0.62, 0, 0.34);
    glow(0.5, 1.02, h * 0.5, 2.1, 0.2);
    glow(0.12, 0.05, h * 0.38, 4.2, 0.16);

    final moon = Offset(w * 0.8 + math.sin(a) * 3, h * 0.34 + math.cos(a) * 4);
    canvas.drawCircle(moon, h * 0.15, Paint()..color = Colors.white.withValues(alpha: 0.22));
    canvas.drawCircle(
      moon,
      h * 0.26,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.22),
    );

    final drift = math.sin(a) * w * 0.02;
    final far = Path()
      ..moveTo(0, h * 0.74)
      ..quadraticBezierTo(w * 0.28 + drift, h * 0.56, w * 0.55, h * 0.72)
      ..quadraticBezierTo(w * 0.8 + drift, h * 0.86, w, h * 0.66)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(far, Paint()..color = Colors.white.withValues(alpha: 0.1));
    final near = Path()
      ..moveTo(0, h * 0.9)
      ..quadraticBezierTo(w * 0.35 - drift, h * 0.74, w * 0.7, h * 0.88)
      ..quadraticBezierTo(w * 0.88 - drift, h * 0.95, w, h * 0.84)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(near, Paint()..color = Colors.white.withValues(alpha: 0.12));

    const stars = [(0.62, 0.2, 7.0), (0.93, 0.6, 5.0), (0.5, 0.42, 4.0), (0.7, 0.62, 5.5), (0.35, 0.18, 4.5)];
    for (final (i, s) in stars.indexed) {
      final twinkle = 0.45 + 0.55 * (0.5 + 0.5 * math.sin(a * 3 + i * 1.7));
      _sparkle(canvas, Offset(w * s.$1, h * s.$2), s.$3 * twinkle, Paint()..color = Colors.white.withValues(alpha: 0.9 * twinkle));
    }
  }

  @override
  bool shouldRepaint(_DreamPainter old) => old.t != t || old.from != from || old.to != to;
}
