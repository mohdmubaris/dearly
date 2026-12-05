import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../data/store.dart';
import '../services/desktop.dart';
import '../ui/glass.dart';
import '../ui/motion.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';

class MiniCard extends StatelessWidget {
  const MiniCard({super.key});

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final store = context.watch<Store>();
    final days = store.daysTogether;
    final next = store.nextDay;
    final note = store.pinnedNote;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const PersonAvatar(me: true, size: 34),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Beat(child: Icon(Icons.favorite_rounded, size: 16, color: d.primary)),
                    ),
                    const PersonAvatar(me: false, size: 34),
                    const Spacer(),
                    IconBtn(
                      icon: Icons.open_in_full_rounded,
                      tooltip: 'Open Dearly',
                      size: 36,
                      onTap: () => Desktop.setMini(false),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: Glass(
                    radius: 26,
                    gradient: d.gradient,
                    borderColor: Colors.transparent,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (days == null)
                          const Icon(Icons.favorite_rounded, color: Colors.white, size: 44)
                        else
                          FittedBox(
                            child: CountUp(value: days, style: Fonts.display(size: 76, color: Colors.white)),
                          ),
                        Text(
                          days == null ? '${store.myFirst} & ${store.partnerFirst}' : 'days together',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
                if (next != null) ...[
                  const SizedBox(height: 10),
                  Tile(
                    title: next.title,
                    subtitle: '${inDays(next.daysLeft)} · ${shortDate(next.date)}',
                    leading: const IconBubble(Icons.event_rounded, size: 38),
                    padding: const EdgeInsets.all(11),
                  ),
                ],
                if (note != null) ...[
                  const SizedBox(height: 10),
                  Glass(
                    radius: 20,
                    padding: const EdgeInsets.all(13),
                    child: Text(
                      note.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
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
