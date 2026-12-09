import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../ui/anim.dart';
import '../ui/art.dart';
import '../ui/brand.dart';
import '../ui/kit.dart';
import '../ui/scenes.dart';
import '../ui/style.dart';
import 'usage.dart';

class _Slide {
  const _Slide(this.title, this.body);

  final String title;
  final String body;
}

class _Look {
  const _Look(this.label, this.caption, this.accent, this.mode);

  final String label;
  final String caption;
  final String accent;
  final ThemeMode mode;

  Palette get palette => paletteFor(accentOf(accent), mode == ThemeMode.dark ? Brightness.dark : Brightness.light);
}

const _looks = {'she': _Look('She', 'Rose, light', 'rose', ThemeMode.light), 'he': _Look('He', 'Violet, dark', 'violet', ThemeMode.dark)};

class _LookCard extends StatelessWidget {
  const _LookCard({required this.look, required this.selected, required this.onTap});

  final _Look look;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final p = look.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: '${look.label}. ${look.caption}',
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedScale(
            scale: selected ? 1 : 0.97,
            duration: Motion.medium,
            curve: Motion.curve,
            child: AnimatedContainer(
              duration: Motion.medium,
              curve: Motion.curve,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: selected ? p.accent : c.edge, width: 2),
                boxShadow: c.lift,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _LookPreview(p: p),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 2, 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(look.label, style: context.tt.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                              Text(look.caption, style: context.tt.bodySmall?.copyWith(color: c.muted)),
                            ],
                          ),
                        ),
                        AnimatedContainer(
                          duration: Motion.medium,
                          curve: Motion.curve,
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: selected ? p.gradient : null,
                            border: selected ? null : Border.all(color: c.line, width: 2),
                          ),
                          child: selected ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
                        ),
                      ],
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

class _LookPreview extends StatelessWidget {
  const _LookPreview({required this.p});

  final Palette p;

  @override
  Widget build(BuildContext context) {
    Widget bar(double width, Color color, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99)),
    );
    return AspectRatio(
      aspectRatio: 0.95,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.edge),
          gradient: RadialGradient(center: const Alignment(0.9, -0.9), radius: 1.2, colors: [Color.lerp(p.bg, p.accent, p.dark ? 0.32 : 0.16)!, p.bg]),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  bar(46, p.ink.withValues(alpha: 0.85), 8),
                  const Spacer(),
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: p.gradient),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              bar(28, p.muted.withValues(alpha: 0.6), 5),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.edge),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(gradient: p.gradient, borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.favorite_rounded, size: 13, color: Colors.white),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          bar(double.infinity, p.ink.withValues(alpha: 0.75), 6),
                          const SizedBox(height: 5),
                          bar(30, p.muted.withValues(alpha: 0.5), 5),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                height: 16,
                decoration: BoxDecoration(gradient: p.gradient, borderRadius: BorderRadius.circular(99)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

TextStyle? firstRunTitle(BuildContext context) =>
    context.tt.headlineMedium?.copyWith(fontSize: 28, fontWeight: FontWeight.w600, letterSpacing: -0.8, height: 1.15);

class Onboarding extends StatefulWidget {
  const Onboarding({super.key});

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  final _pages = PageController();
  int _index = 0;

  static const _slides = [
    _Slide('Remember what they love', 'Keep their favourite food, flowers, sizes and all the little things in one place.'),
    _Slide('Never miss a special day', 'Countdowns and reminders for birthdays, anniversaries and every date that matters.'),
    _Slide('Stay close, even far apart', 'Love notes, moods, two clocks and small games you can play together.'),
  ];

  int _step = 0;
  String _person = '';
  String _mode = '';

  void _choose() => setState(() => _step = 1);

  void _pick(String person) {
    final store = context.read<Store>();
    Haptic.light();
    setState(() => _person = person);
    final look = _looks[person]!;
    store.accent = look.accent;
    store.themeMode = look.mode;
  }

  void _finish() {
    final store = context.read<Store>();
    store.usage = _mode;
    store.onboarded = true;
  }

  void _next() {
    if (_index == _slides.length - 1) {
      _choose();
    } else if (Motion.off(context)) {
      _pages.jumpToPage(_index + 1);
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
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(pagePad, 12, 10, 0),
                    child: Row(
                      children: [
                        const Brand(size: 28),
                        const Spacer(),
                        SizedBox(
                          height: 44,
                          child: _step > 0
                              ? QuietButton(label: 'Back', icon: Icons.arrow_back_rounded, onPressed: () => setState(() => _step--))
                              : QuietButton(label: 'Skip', onPressed: _choose),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Offstage(
                          offstage: _step > 0,
                          child: TickerMode(enabled: _step == 0, child: _intro(context)),
                        ),
                        if (_step == 1) _personStep(context),
                        if (_step == 2) _choice(context),
                      ],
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

  Widget _personStep(BuildContext context) {
    final c = context.c;
    return Column(
      key: const ValueKey('person'),
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(pagePad, 18, pagePad, 20),
            child: FadeIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('She or he?', style: firstRunTitle(context)),
                  const SizedBox(height: 6),
                  Text(
                    'We set Ourly\'s colours to suit you. You can change them any time in Settings.',
                    style: context.tt.bodyMedium?.copyWith(color: c.muted),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final entry in _looks.entries) ...[
                        if (entry.key != _looks.keys.first) const SizedBox(width: 12),
                        Expanded(
                          child: _LookCard(look: entry.value, selected: _person == entry.key, onTap: () => _pick(entry.key)),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(pagePad, 8, pagePad, 16),
          child: PrimaryButton(
            dark: true,
            label: _person.isEmpty ? 'Choose one to continue' : 'Continue',
            onPressed: _person.isEmpty ? null : () => setState(() => _step = 2),
          ),
        ),
      ],
    );
  }

  Widget _choice(BuildContext context) {
    final c = context.c;
    return Column(
      key: const ValueKey('choice'),
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(pagePad, 18, pagePad, 20),
            child: FadeIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('How will you use Ourly?', style: firstRunTitle(context)),
                  const SizedBox(height: 6),
                  Text('Pick what fits. You can change it any time in Settings.', style: context.tt.bodyMedium?.copyWith(color: c.muted)),
                  const SizedBox(height: 20),
                  UsagePicker(value: _mode, onChanged: (m) => setState(() => _mode = m)),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(pagePad, 8, pagePad, 16),
          child: PrimaryButton(dark: true, label: _mode.isEmpty ? 'Choose one to continue' : 'Continue', onPressed: _mode.isEmpty ? null : _finish),
        ),
      ],
    );
  }

  Widget _intro(BuildContext context) {
    final c = context.c;
    final last = _index == _slides.length - 1;
    return Column(
      key: const ValueKey('intro'),
      children: [
        Expanded(
          child: PageView.builder(
            controller: _pages,
            itemCount: _slides.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => AnimatedBuilder(
              animation: _pages,
              builder: (context, child) {
                final page = _pages.hasClients && _pages.position.haveDimensions ? (_pages.page ?? _index.toDouble()) : _index.toDouble();
                return _SlideView(slide: _slides[i], art: _art(i), shift: (i - page).clamp(-1.0, 1.0));
              },
            ),
          ),
        ),
        Semantics(
          label: 'Page ${_index + 1} of ${_slides.length}',
          excludeSemantics: true,
          child: Row(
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
                    color: i == _index ? null : c.line,
                    gradient: i == _index ? c.gradient : null,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(pagePad, 22, pagePad, 16),
          child: Center(
            child: SizedBox(
              width: 220,
              child: PrimaryButton(dark: true, label: last ? 'Get started' : 'Next', onPressed: _next),
            ),
          ),
        ),
      ],
    );
  }
}

Widget _art(int index) => switch (index) {
  0 => const Cluster(
    center: Logo(size: 104, animated: true),
    spots: [
      Spot(-90, 0.84, 60, IconTile(Icons.restaurant_rounded, tone: Pastel.peach, turn: -0.12)),
      Spot(-45, 0.62, 48, ArtChip(seed: 9, turn: 0.1)),
      Spot(-12, 0.92, 65, IconTile(Icons.local_florist_outlined, tone: Pastel.pink, turn: 0.14)),
      Spot(25, 0.64, 50, IconTile(Icons.coffee_outlined, tone: Pastel.lemon, turn: -0.08)),
      Spot(56, 0.93, 60, ArtChip(seed: 13, turn: -0.12)),
      Spot(92, 0.7, 48, IconTile(Icons.diamond_outlined, tone: Pastel.blue, turn: 0.1)),
      Spot(126, 0.92, 65, IconTile(Icons.card_giftcard_rounded, tone: Pastel.lilac, turn: -0.14)),
      Spot(160, 0.62, 48, IconTile(Icons.music_note_rounded, tone: Pastel.mint, turn: 0.12)),
      Spot(193, 0.93, 58, ArtChip(seed: 21, turn: 0.08)),
      Spot(228, 0.64, 46, IconTile(Icons.palette_outlined, tone: Pastel.pink, turn: -0.1)),
      Spot(-124, 0.95, 50, IconTile(Icons.checkroom_rounded, tone: Pastel.blue, turn: 0.12)),
    ],
  ),
  1 => const _DaysArt(),
  _ => const Cluster(
    center: _Pair(),
    spots: [
      Spot(-90, 0.86, 55, FaceBlob('loved', size: 55)),
      Spot(-50, 0.64, 48, IconTile(Icons.mail_outline_rounded, tone: Pastel.lilac, turn: 0.12)),
      Spot(-14, 0.93, 60, ArtChip(seed: 25, turn: -0.1)),
      Spot(24, 0.7, 50, FaceBlob('happy', size: 50)),
      Spot(60, 0.92, 58, IconTile(Icons.sports_esports_outlined, tone: Pastel.mint, turn: 0.14)),
      Spot(100, 0.72, 48, FaceBlob('calm', size: 48)),
      Spot(136, 0.92, 62, IconTile(Icons.schedule_rounded, tone: Pastel.blue, turn: -0.12)),
      Spot(172, 0.66, 48, FaceBlob('excited', size: 48)),
      Spot(205, 0.93, 58, IconTile(Icons.favorite_rounded, tone: Pastel.pink, turn: 0.1)),
      Spot(-128, 0.9, 53, FaceBlob('missing', size: 53)),
    ],
  ),
};

class _Pair extends StatelessWidget {
  const _Pair();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      width: 132,
      height: 92,
      child: Stack(
        children: [
          Positioned(left: 0, top: 4, child: Orb(size: 84, color: c.accent)),
          Positioned(right: 0, top: 4, child: Orb(size: 84, color: c.partnerTone)),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: c.dark ? c.surface : Colors.white,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Icon(Icons.favorite_rounded, size: 17, color: c.accent),
            ),
          ),
        ],
      ),
    );
  }
}

class _DaysArt extends StatelessWidget {
  const _DaysArt();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 300,
      height: 300,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          PopIn(
            order: 0,
            child: _Tilt(
              child: PhoneMock(
                width: 210,
                notes: [
                  (IconTile(Icons.cake_rounded, tone: Pastel.pink), 'Birthday in 7 days', 'A little time to plan something lovely.'),
                  (
                    Orb(size: 32, glow: false, child: Icon(Icons.favorite_rounded, color: Colors.white, size: 15)),
                    'Our anniversary is today',
                    'Make it a good one.',
                  ),
                  (IconTile(Icons.push_pin_outlined, tone: Pastel.lemon), 'Book the table', 'Reminder from Ourly'),
                ],
              ),
            ),
          ),
          Positioned(left: -4, bottom: 18, child: PopIn(order: 4, child: FaceBlob('loved', size: 40))),
          Positioned(
            right: 2,
            bottom: 40,
            child: PopIn(
              order: 5,
              child: SizedBox.square(dimension: 38, child: IconTile(Icons.event_rounded, tone: Pastel.lilac, turn: 0.14)),
            ),
          ),
          Positioned(
            left: 40,
            bottom: -8,
            child: PopIn(
              order: 6,
              child: SizedBox.square(dimension: 30, child: IconTile(Icons.favorite_rounded, tone: Pastel.mint, turn: -0.12)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tilt extends StatelessWidget {
  const _Tilt({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (Motion.off(context)) return child;
    return Looping(
      duration: const Duration(seconds: 7),
      builder: (context, t, child) {
        final a = t * 2 * math.pi;
        final m = Matrix4.identity()
          ..setEntry(3, 2, 0.0013)
          ..rotateX(math.cos(a) * 0.05)
          ..rotateY(math.sin(a) * 0.09);
        return Transform(alignment: Alignment.center, transform: m, child: child);
      },
      child: child,
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide, required this.art, this.shift = 0});

  final _Slide slide;
  final Widget art;
  final double shift;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 12),
              child: Transform.translate(
                offset: Offset(shift * 90, 0),
                child: Transform.scale(
                  scale: 1 - shift.abs() * 0.12,
                  child: FittedBox(
                    alignment: const Alignment(0, 0.6),
                    child: Padding(padding: const EdgeInsets.all(26), child: art),
                  ),
                ),
              ),
            ),
          ),
          Opacity(
            opacity: (1 - shift.abs() * 1.4).clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(shift * 40, 0),
              child: Column(
                children: [
                  Text(slide.title, textAlign: TextAlign.center, style: firstRunTitle(context)),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Text(
                      slide.body,
                      textAlign: TextAlign.center,
                      style: context.tt.bodyLarge?.copyWith(color: context.c.muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
