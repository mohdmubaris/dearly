import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import 'dates.dart';
import 'models.dart';

enum HintGo { partner, days, moments, bucket, notes, distance, play, since }

class Hint {
  const Hint(this.icon, this.text, this.go, [this.arg]);

  final IconData icon;
  final String text;
  final HintGo go;
  final String? arg;
}

DateTime? partnerClock(Store store) {
  final offset = store.partnerProfile?.data['offset'];
  if (offset is! num) return null;
  return DateTime.now().toUtc().add(Duration(seconds: offset.toInt()));
}

List<Hint> hintsFor(Store store, {int limit = 3, bool asks = true}) {
  final out = <Hint>[];
  final name = store.partnerFirst;
  final now = DateTime.now();

  if (store.since == null) {
    out.add(const Hint(Icons.favorite_rounded, 'Add the day you got together', HintGo.since));
  }

  final next = store.nextDay;
  if (next != null && next.daysLeft <= 14 && !next.milestone) {
    final gifts = store.facts(aboutPartner: true, category: 'gifts').length;
    final when = next.daysLeft == 0 ? 'is today' : 'is ${inDays(next.daysLeft).toLowerCase()}';
    out.add(
      Hint(
        Icons.card_giftcard_rounded,
        gifts == 0 ? '${next.title} $when. Save a gift idea.' : '${next.title} $when. You saved $gifts gift ${gifts == 1 ? 'idea' : 'ideas'}.',
        HintGo.partner,
        'gifts',
      ),
    );
  }

  final mood = store.moodOf(store.partnerId);
  if (mood != null && now.difference(mood.createdAt).inHours < 24) {
    final id = mood.s('mood');
    if (id == 'missing') {
      out.add(Hint(Icons.mail_rounded, '$name misses you. Leave a note.', HintGo.notes));
    } else if (id == 'stressed' || id == 'sad' || id == 'tired') {
      final comfort = [...store.facts(aboutPartner: true, category: 'drinks'), ...store.facts(aboutPartner: true, category: 'food')];
      final phrase = moodPhrase(id);
      out.add(
        Hint(
          Icons.spa_rounded,
          comfort.isEmpty ? '$name $phrase. Check in.' : '$name $phrase. ${comfort.first.text} might help.',
          HintGo.partner,
          comfort.isEmpty ? null : comfort.first.category,
        ),
      );
    }
  }

  for (final n in store.all(Kind.note)) {
    final open = n.t('openOn');
    if (open == null || store.isMine(n)) continue;
    final left = daysBetween(now, open);
    if (left >= 0 && left <= 3) {
      out.add(
        Hint(Icons.lock_clock_rounded, left == 0 ? 'A letter from $name opens today' : 'A letter from $name opens ${inDays(left).toLowerCase()}', HintGo.notes),
      );
      break;
    }
  }

  if (store.waitingGames() > 0) {
    out.add(const Hint(Icons.sports_esports_rounded, 'It is your move', HintGo.play));
  }

  final clock = partnerClock(store);
  if (clock != null && store.profile.data['offset'] is num) {
    if (clock.hour >= 6 && clock.hour < 9) {
      out.add(Hint(Icons.wb_twilight_rounded, 'It is morning for $name. Say good morning.', HintGo.distance));
    } else if (clock.hour >= 22) {
      out.add(Hint(Icons.bedtime_rounded, '$name is winding down. Say goodnight.', HintGo.distance));
    }
  }

  const prompts = {'food': 'favourite dish', 'flowers': 'favourite flower', 'sizes': 'ring or clothes size', 'colors': 'favourite colour'};
  for (final entry in asks ? prompts.entries : const <MapEntry<String, String>>[]) {
    if (store.facts(aboutPartner: true, category: entry.key).isEmpty) {
      out.add(Hint(Icons.edit_note_rounded, 'What is $name\'s ${entry.value}?', HintGo.partner, entry.key));
      break;
    }
  }

  final open = store.all(Kind.bucket).where((b) => !b.done).toList();
  if (open.isNotEmpty) {
    final recent = store.all(Kind.bucket).any((b) {
      final at = b.t('doneAt');
      return b.done && at != null && now.difference(at).inDays < 30;
    });
    if (!recent) out.add(const Hint(Icons.flag_rounded, 'Pick one bucket list plan for this month', HintGo.bucket));
  }

  final moments = store.moments(includeLocked: true);
  if (moments.isEmpty || now.difference(moments.first.date ?? moments.first.createdAt).inDays > 21) {
    out.add(const Hint(Icons.photo_camera_rounded, 'Save a moment from this week', HintGo.moments));
  }

  return out.take(limit).toList();
}
