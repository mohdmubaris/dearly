import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../ui/glass.dart';
import '../ui/logo.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';

class _Slide {
  const _Slide(this.title, this.body, this.scene);

  final String title;
  final String body;
  final Widget scene;
}

class Onboarding extends StatefulWidget {
  const Onboarding({super.key});

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  final _pages = PageController();
  int _index = 0;

  static const _slides = [
    _Slide(
      'Everything they love',
      'Dishes, colours, sizes, flowers and the little things. All in one place.',
      _Scene(
        center: Logo(size: 104, animated: true),
        chips: [
          (Icons.restaurant_rounded, 'Butter chicken', Alignment(-0.95, -0.72)),
          (Icons.local_florist_rounded, 'White tulips', Alignment(0.95, -0.5)),
          (Icons.straighten_rounded, 'Ring 6', Alignment(-0.8, 0.7)),
          (Icons.palette_rounded, 'Lavender', Alignment(0.85, 0.82)),
        ],
      ),
    ),
    _Slide(
      'Never miss a day',
      'Countdowns, reminders and widgets for every birthday and anniversary.',
      _Scene(
        center: Ring(
          progress: 0.72,
          size: 132,
          stroke: 12,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('12', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800, height: 1)),
              Text('days', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        chips: [
          (Icons.cake_rounded, 'Birthday', Alignment(-0.9, -0.75)),
          (Icons.notifications_active_rounded, 'Reminder', Alignment(0.95, -0.35)),
          (Icons.favorite_rounded, 'Anniversary', Alignment(-0.75, 0.82)),
          (Icons.widgets_rounded, 'Widget', Alignment(0.8, 0.8)),
        ],
      ),
    ),
    _Slide(
      'Close, even far apart',
      'Notes, moods, two clocks and small games you play together.',
      _Scene(
        center: _Pair(),
        chips: [
          (Icons.sports_esports_rounded, 'Games', Alignment(-0.9, -0.78)),
          (Icons.mail_rounded, 'Love notes', Alignment(0.9, -0.62)),
          (Icons.schedule_rounded, 'Two clocks', Alignment(-0.8, 0.82)),
          (Icons.place_rounded, 'Our places', Alignment(0.85, 0.78)),
        ],
      ),
    ),
  ];

  void _finish() => context.read<Store>().onboarded = true;

  void _next() {
    if (_index == _slides.length - 1) {
      _finish();
    } else {
      _pages.nextPage(duration: Motion.slow, curve: Motion.curve);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 14, 14, 0),
                    child: Row(
                      children: [
                        const Brand(size: 30),
                        const Spacer(),
                        TextButton(onPressed: _finish, child: const Text('Skip')),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pages,
                      itemCount: _slides.length,
                      onPageChanged: (i) => setState(() => _index = i),
                      itemBuilder: (context, i) {
                        final slide = _slides[i];
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(child: slide.scene),
                              const SizedBox(height: 28),
                              Text(slide.title, textAlign: TextAlign.center, style: Fonts.display(size: 44, color: d.ink)),
                              const SizedBox(height: 12),
                              Text(
                                slide.body,
                                textAlign: TextAlign.center,
                                style: context.tt.bodyLarge?.copyWith(color: d.muted),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _slides.length; i++)
                        AnimatedContainer(
                          duration: Motion.medium,
                          curve: Motion.curve,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _index ? 26 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == _index ? d.primary : d.line,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
                    child: PrimaryButton(
                      label: _index == _slides.length - 1 ? 'Get started' : 'Next',
                      icon: _index == _slides.length - 1 ? Icons.favorite_rounded : null,
                      onPressed: _next,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Scene extends StatelessWidget {
  const _Scene({required this.center, required this.chips});

  final Widget center;
  final List<(IconData, String, Alignment)> chips;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxHeight: 300, maxWidth: 400),
    child: Stack(
      children: [
        Center(child: Entrance(scale: true, child: center)),
        for (var i = 0; i < chips.length; i++)
          Align(
            alignment: chips[i].$3,
            child: Entrance(
              index: i + 2,
              child: Floaty(
                phase: i * 0.27,
                seconds: 4 + i % 2,
                child: Glass(
                  radius: 99,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(chips[i].$1, size: 18, color: context.d.primary),
                      const SizedBox(width: 8),
                      Text(chips[i].$2, style: context.tt.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _Pair extends StatelessWidget {
  const _Pair();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Avatar(name: 'A', size: 78),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Beat(child: Icon(Icons.favorite_rounded, size: 36, color: context.d.primary)),
      ),
      const Avatar(name: 'M', size: 78, alt: true),
    ],
  );
}
