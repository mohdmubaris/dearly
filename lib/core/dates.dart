import 'package:intl/intl.dart';

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime get today => dayOf(DateTime.now());

int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days, d.hour, d.minute);

DateTime _clamped(int year, int month, int day, [int hour = 0, int minute = 0]) {
  final last = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > last ? last : day, hour, minute);
}

DateTime nextYearly(DateTime date, [DateTime? from]) {
  final base = dayOf(from ?? DateTime.now());
  var next = _clamped(base.year, date.month, date.day);
  if (next.isBefore(base)) next = _clamped(base.year + 1, date.month, date.day);
  return next;
}

DateTime nextRepeat(DateTime at, String repeat, DateTime after) {
  if (repeat == 'none' || at.isAfter(after)) return at;
  var next = at;
  var guard = 0;
  while (!next.isAfter(after) && guard < 4000) {
    guard++;
    next = switch (repeat) {
      'daily' => DateTime(next.year, next.month, next.day + 1, next.hour, next.minute),
      'weekly' => DateTime(next.year, next.month, next.day + 7, next.hour, next.minute),
      'monthly' => _clamped(next.year, next.month + 1, at.day, next.hour, next.minute),
      'yearly' => _clamped(next.year + 1, at.month, at.day, next.hour, next.minute),
      _ => next.add(const Duration(days: 36500)),
    };
  }
  return next;
}

String isoDay(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

String longDate(DateTime d) => DateFormat('d MMM yyyy').format(d);

String shortDate(DateTime d) => DateFormat('d MMM').format(d);

String monthYear(DateTime d) => DateFormat('MMMM yyyy').format(d);

String weekday(DateTime d) => DateFormat('EEEE').format(d);

String clock(DateTime d) => DateFormat('h:mm a').format(d);

String dateTimeLabel(DateTime d) => '${friendlyDay(d)}, ${clock(d)}';

String friendlyDay(DateTime d) {
  final diff = daysBetween(DateTime.now(), d);
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Tomorrow';
  if (diff == -1) return 'Yesterday';
  if (diff > 1 && diff < 7) return weekday(d);
  return d.year == DateTime.now().year ? shortDate(d) : longDate(d);
}

String inDays(int days) {
  if (days == 0) return 'Today';
  if (days == 1) return 'Tomorrow';
  if (days < 0) return days == -1 ? 'Yesterday' : '${-days} days ago';
  if (days < 60) return 'in $days days';
  if (days < 365) return 'in ${(days / 30.44).round()} months';
  return 'in ${(days / 365.25).toStringAsFixed(1)} years';
}

String ago(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  if (diff.inDays < 7) return '${diff.inDays} d ago';
  return shortDate(d);
}

String greeting([DateTime? now]) {
  final h = (now ?? DateTime.now()).hour;
  if (h < 5) return 'Good night';
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  return 'Good evening';
}

String together(DateTime since, [DateTime? now]) {
  final n = dayOf(now ?? DateTime.now());
  var years = n.year - since.year;
  var months = n.month - since.month;
  var days = n.day - since.day;
  if (days < 0) {
    months--;
    days += DateTime(n.year, n.month, 0).day;
  }
  if (months < 0) {
    years--;
    months += 12;
  }
  final parts = <String>[
    if (years > 0) '$years ${years == 1 ? 'year' : 'years'}',
    if (months > 0) '$months ${months == 1 ? 'month' : 'months'}',
    if (days > 0 || (years == 0 && months == 0)) '$days ${days == 1 ? 'day' : 'days'}',
  ];
  return parts.join(', ');
}
