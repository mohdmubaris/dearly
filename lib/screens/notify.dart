import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../data/store.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import '../ui/scenes.dart';
import '../ui/style.dart';
import 'onboarding.dart';

class NotifyAsk extends StatelessWidget {
  const NotifyAsk({super.key, required this.onAllow, required this.onLater, this.busy = false});

  final VoidCallback onAllow;
  final VoidCallback onLater;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final name = store.partnerFirst;
    final solo = store.solo;
    final birthday = (
      const IconTile(Icons.cake_rounded, tone: Pastel.pink),
      '$name\'s birthday',
      '${_capital(inDays(7))}. A little time to plan something lovely.',
    );
    final notes = solo
        ? [birthday, (const IconTile(Icons.push_pin_outlined, tone: Pastel.lemon), 'Book the table', 'Reminder from Ourly')]
        : [(const PersonAvatar(me: false, size: 32), 'A letter opens today', '$name sealed it for you.'), birthday];

    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 12),
                        child: FittedBox(
                          alignment: const Alignment(0, 0.6),
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: SizedBox(
                              width: 300,
                              height: 290,
                              child: Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.topCenter,
                                children: [
                                  PopIn(order: 0, child: PhoneMock(width: 210, notes: notes)),
                                  const Positioned(left: -4, bottom: 16, child: PopIn(order: 4, child: FaceBlob('loved', size: 40))),
                                  const Positioned(
                                    right: 2,
                                    bottom: 38,
                                    child: PopIn(
                                      order: 5,
                                      child: SizedBox.square(dimension: 38, child: IconTile(Icons.notifications_none_rounded, tone: Pastel.lilac, turn: 0.14)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Text(
                      solo ? 'Never miss a date that matters' : 'Don\'t miss a thing from $name',
                      textAlign: TextAlign.center,
                      style: firstRunTitle(context),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      solo
                          ? 'We let you know before birthdays and special days, and at the times you pick for reminders. You can change this any time in Settings.'
                          : 'We let you know before birthdays and special days, at the times you pick for reminders, and when $name\'s letter opens. You can change this any time in Settings.',
                      textAlign: TextAlign.center,
                      style: context.tt.bodyLarge?.copyWith(color: c.muted),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: 260,
                      child: PrimaryButton(dark: true, label: 'Turn on notifications', loading: busy, onPressed: onAllow),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 44,
                      child: QuietButton(label: 'Another time', color: c.muted, onPressed: busy ? null : onLater),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
