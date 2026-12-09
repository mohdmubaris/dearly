import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/usage.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../ui/anim.dart';
import '../ui/kit.dart';
import '../ui/style.dart';

class UsagePicker extends StatelessWidget {
  const UsagePicker({super.key, required this.value, required this.onChanged, this.partner = 'your partner'});

  final String value;
  final ValueChanged<String> onChanged;
  final String partner;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      _UsageCard(mode: Usage.solo, icon: Icons.person_outline_rounded, partner: partner, selected: value == Usage.solo, onTap: () => onChanged(Usage.solo)),
      const SizedBox(height: 12),
      _UsageCard(
        mode: Usage.together,
        icon: Icons.people_outline_rounded,
        partner: partner,
        selected: value == Usage.together,
        onTap: () => onChanged(Usage.together),
      ),
    ],
  );
}

class _UsageCard extends StatelessWidget {
  const _UsageCard({required this.mode, required this.icon, required this.partner, required this.selected, required this.onTap});

  final String mode;
  final IconData icon;
  final String partner;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: Usage.title(mode),
      child: Pressable(
        onTap: onTap,
        radius: 20,
        child: AnimatedContainer(
          duration: Motion.fast,
          padding: EdgeInsets.all(selected ? 15 : 16),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? c.accent : c.line, width: selected ? 2 : 1),
            boxShadow: c.lift,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconSquare(icon, size: 44, solid: selected),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(Usage.title(mode), style: context.tt.titleMedium),
                        const SizedBox(height: 2),
                        Text(Usage.summary(mode, partner), style: context.tt.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _Check(selected: selected),
                ],
              ),
              const SizedBox(height: 14),
              Divider(height: 1, color: c.line),
              const SizedBox(height: 4),
              for (final (featureIcon, text) in Usage.features(mode, sync: Cloud.on))
                Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(featureIcon, size: 18, color: selected ? c.accent : c.faint),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(text, style: context.tt.bodyMedium?.copyWith(color: selected ? c.ink : c.muted, height: 1.3)),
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

class _Check extends StatelessWidget {
  const _Check({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AnimatedContainer(
      duration: Motion.fast,
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? c.accent : Colors.transparent,
        border: Border.all(color: selected ? c.accent : c.faint, width: 2),
      ),
      child: selected ? Icon(Icons.check_rounded, size: 16, color: c.onAccent) : null,
    );
  }
}

class UsageForm extends StatefulWidget {
  const UsageForm({super.key});

  @override
  State<UsageForm> createState() => _UsageFormState();
}

class _UsageFormState extends State<UsageForm> {
  late String _mode = context.read<Store>().solo ? Usage.solo : Usage.together;

  void _save() {
    final store = context.read<Store>();
    final cloud = context.read<Cloud>();
    final before = store.solo ? Usage.solo : Usage.together;
    Navigator.of(context).pop();
    if (_mode == before) return;
    store.usage = _mode;
    final tip = _mode == Usage.together && Cloud.on && !store.isDemo && !cloud.paired ? ' Share your code with ${store.partnerFirst} below to connect.' : '';
    toast(context, 'Ourly is set to ${Usage.title(_mode)}.$tip');
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final cloud = context.watch<Cloud>();
    final c = context.c;
    final warn = _mode == Usage.solo && cloud.paired;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        UsagePicker(value: _mode, partner: store.partnerFirst, onChanged: (m) => setState(() => _mode = m)),
        const SizedBox(height: 16),
        AnimatedSize(
          duration: Motion.medium,
          curve: Motion.curve,
          alignment: Alignment.topCenter,
          child: warn
              ? Callout(
                  icon: Icons.warning_amber_rounded,
                  color: c.warn,
                  title: 'You are connected with ${store.partnerFirst}',
                  body: 'Shared parts are hidden for you, and you stay connected until you disconnect in Settings.',
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(Icons.info_outline_rounded, size: 18, color: c.faint),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('Nothing you saved is deleted when you switch. Hidden parts come back if you switch again.', style: context.tt.bodySmall),
                    ),
                  ],
                ),
        ),
        FormActions(onSave: _save, label: 'Save choice'),
      ],
    );
  }
}

void chooseUsage(BuildContext context) =>
    showSheet<void>(context, title: 'How you use Ourly', subtitle: 'Choose who uses the app. You can switch back any time.', builder: (_) => const UsageForm());
