import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../data/store.dart';
import '../services/desktop.dart';
import '../ui/anim.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import '../ui/art.dart';

class MiniCard extends StatelessWidget {
  const MiniCard({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.watch<Store>();
    final days = store.daysTogether;
    final next = store.nextDay;
    final note = store.pinnedNote;
    final me = store.myFirst.isEmpty ? 'You' : store.myFirst;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const SizedBox(
                      width: 54,
                      height: 32,
                      child: Stack(
                        children: [
                          Positioned(left: 0, child: PersonAvatar(me: true, size: 32)),
                          Positioned(right: 0, child: PersonAvatar(me: false, size: 32)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text('$me and ${store.partnerFirst}', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
                    ),
                    const SizedBox(width: 8),
                    RoundButton(icon: Icons.open_in_full_rounded, tooltip: 'Open Ourly', size: 36, onTap: () => Desktop.setMini(false)),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Panel(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Pulse(
                            child: Icon(Icons.favorite_rounded, color: c.accent, size: days == null ? 36 : 22),
                          ),
                          const SizedBox(height: 8),
                          if (days == null) ...[
                            Text('Days together', textAlign: TextAlign.center, style: context.tt.titleMedium),
                            const SizedBox(height: 2),
                            Text('Add the date you got together in Ourly to start counting.', textAlign: TextAlign.center, style: context.tt.bodySmall),
                          ] else ...[
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: CountUp(
                                  value: days,
                                  style: context.tt.headlineLarge?.copyWith(fontSize: 60, height: 1, letterSpacing: -2, color: c.accent),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(days == 1 ? 'day together' : 'days together', style: context.tt.labelLarge?.copyWith(color: c.muted)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                if (next != null) ...[
                  const SizedBox(height: 10),
                  Panel(
                    padding: const EdgeInsets.all(12),
                    radius: 16,
                    child: Row(
                      children: [
                        const IconSquare(Icons.event_outlined, size: 34),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(next.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
                              Text(
                                '${inDays(next.daysLeft)}, ${shortDate(next.date)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.tt.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (note != null) ...[
                  const SizedBox(height: 10),
                  Panel(
                    padding: const EdgeInsets.all(12),
                    radius: 16,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.format_quote_rounded, size: 20, color: c.accent),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(note.text, maxLines: 3, overflow: TextOverflow.ellipsis, style: context.tt.bodyMedium),
                        ),
                      ],
                    ),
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
