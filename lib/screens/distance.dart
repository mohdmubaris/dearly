import 'dart:async';
import 'dart:math' as math;

import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/hints.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../services/geo.dart';
import '../ui/glass.dart';
import '../ui/motion.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';
import 'days.dart';

class DistanceScreen extends StatefulWidget {
  const DistanceScreen({super.key});

  @override
  State<DistanceScreen> createState() => _DistanceScreenState();
}

class _DistanceScreenState extends State<DistanceScreen> {
  Weather? _mine;
  Weather? _theirs;
  Timer? _tick;
  bool _miles = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final store = context.read<Store>();
    final me = store.profile;
    final them = store.partnerProfile;
    final offset = DateTime.now().timeZoneOffset.inSeconds;
    if (me.data['offset'] != offset) store.update(me, {'offset': offset});
    final theirs = them != null && them.hasLocation;
    if (!me.hasLocation && !theirs) return;
    setState(() => _loading = true);
    final results = await Future.wait([
      me.hasLocation ? Geo.weather(LatLng(me.lat!, me.lng!)) : Future<Weather?>.value(),
      theirs ? Geo.weather(LatLng(them.lat!, them.lng!)) : Future<Weather?>.value(),
    ]);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _mine = results[0] ?? _mine;
      _theirs = results[1] ?? _theirs;
    });
    final w = results[1];
    if (them != null && w != null && !store.paired && them.data['offset'] != w.offsetSeconds) {
      store.update(them, {'offset': w.offsetSeconds});
    }
  }

  Future<void> _setCity({required bool mine}) async {
    final store = context.read<Store>();
    final picked = await showSheet<GeoPlace>(context, title: mine ? 'Your city' : '${store.partnerFirst}\'s city', builder: (_) => const _CitySearch());
    if (picked == null || !mounted) return;
    final target = mine ? store.profile : store.ensurePartnerProfile();
    store.update(target, {'city': picked.name, 'lat': picked.point.latitude, 'lng': picked.point.longitude});
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final me = store.profile;
    final them = store.partnerProfile;
    final name = store.partnerFirst;
    final theirTime = partnerClock(store);
    final both = me.hasLocation && them != null && them.hasLocation;
    final km = both ? Geo.km(LatLng(me.lat!, me.lng!), LatLng(them.lat!, them.lng!)) : null;
    Upcoming? reunion;
    for (final u in store.upcomingDays()) {
      if (u.type == 'reunion' || u.type == 'trip') {
        reunion = u;
        break;
      }
    }
    final canSetTheirs = !store.paired;

    return Screen(
      title: 'Far apart',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
        children: [
          Entrance(
            child: Glass(
              radius: 30,
              gradient: d.gradient,
              borderColor: Colors.white.withValues(alpha: 0.18),
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
              child: Column(
                children: [
                  SizedBox(
                    height: 96,
                    child: Loop(
                      duration: const Duration(seconds: 6),
                      builder: (context, t, _) => CustomPaint(size: const Size(double.infinity, 96), painter: _ArcPainter(t)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (km == null)
                    const Text(
                      'Add both cities',
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                    )
                  else ...[
                    Tap(
                      radius: 16,
                      onTap: () => setState(() => _miles = !_miles),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          CountUp(
                            value: (_miles ? km * 0.621371 : km).round(),
                            style: Fonts.display(size: 62, color: Colors.white, height: 1),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 6, bottom: 9),
                            child: Text(
                              _miles ? 'miles' : 'km',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      km < 30 ? 'Same city tonight' : 'between you and $name',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontWeight: FontWeight.w600),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Entrance(
            index: 1,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _CityCard(
                    me: true,
                    title: 'You',
                    city: me.s('city'),
                    time: DateTime.now(),
                    weather: _mine,
                    loading: _loading && me.hasLocation,
                    onTap: () => _setCity(mine: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _CityCard(
                    me: false,
                    title: name,
                    city: them?.s('city') ?? '',
                    time: theirTime,
                    weather: _theirs,
                    loading: _loading && them != null && them.hasLocation,
                    onTap: canSetTheirs ? () => _setCity(mine: false) : null,
                  ),
                ),
              ],
            ),
          ),
          if (theirTime != null) ...[
            const SizedBox(height: 14),
            Entrance(
              index: 2,
              child: Tile(
                title: _moment(theirTime, name),
                subtitle: _gap(store),
                leading: IconBubble(
                  theirTime.hour >= 6 && theirTime.hour < 19 ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded,
                ),
              ),
            ),
          ],
          const SectionTitle('Next time together'),
          Entrance(
            index: 3,
            child: reunion == null
                ? Tile(
                    title: 'Plan the next visit',
                    subtitle: 'Start a countdown you can both watch',
                    leading: const IconBubble(Icons.flight_takeoff_rounded),
                    trailing: Icon(Icons.add_rounded, color: d.primary),
                    onTap: () => editDay(context, type: 'reunion'),
                  )
                : Glass(
                    gradient: d.wash,
                    onTap: reunion.item == null ? null : () => editDay(context, item: reunion!.item),
                    child: Row(
                      children: [
                        Ring(
                          progress: 1 - (reunion.daysLeft / 120).clamp(0.0, 1.0),
                          size: 78,
                          stroke: 8,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('${reunion.daysLeft}', style: context.tt.titleLarge?.copyWith(height: 1, fontSize: 22)),
                              Text(reunion.daysLeft == 1 ? 'day' : 'days', style: context.tt.bodySmall?.copyWith(fontSize: 11)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(reunion.title, style: context.tt.titleMedium),
                              const SizedBox(height: 2),
                              Text('${weekday(reunion.date)}, ${longDate(reunion.date)}', style: context.tt.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          const SectionTitle('Reach out'),
          Entrance(
            index: 4,
            child: Row(
              children: [
                for (final ping in pings.take(4))
                  Expanded(
                    child: Builder(
                      builder: (button) => Tap(
                        radius: 20,
                        scale: 0.88,
                        onTap: () {
                          store.sendPing(ping.id);
                          Haptic.success();
                          Celebrate.hearts(button, origin: Celebrate.centerOf(button), icon: ping.icon);
                          toast(context, '${ping.label} sent to $name');
                        },
                        child: Column(
                          children: [
                            IconBubble(ping.icon, size: 54),
                            const SizedBox(height: 6),
                            Text(
                              ping.hint.isEmpty ? ping.label : ping.hint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.tt.labelSmall?.copyWith(color: d.muted, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.shield_rounded, size: 14, color: d.faint),
              const SizedBox(width: 6),
              Text('Only your chosen city is shared. Never live location.', style: context.tt.bodySmall?.copyWith(color: d.faint)),
            ],
          ),
        ],
      ),
    );
  }

  static String _moment(DateTime time, String name) {
    final h = time.hour;
    final part = h < 5
        ? 'the middle of the night'
        : h < 12
        ? 'morning'
        : h < 17
        ? 'afternoon'
        : h < 22
        ? 'evening'
        : 'late night';
    return 'It is $part for $name';
  }

  static String? _gap(Store store) {
    final theirs = store.partnerProfile?.data['offset'];
    if (theirs is! num) return null;
    final diff = (theirs.toInt() - DateTime.now().timeZoneOffset.inSeconds) / 3600;
    if (diff == 0) return 'Same time zone';
    final hours = diff.abs() == diff.abs().roundToDouble() ? diff.abs().round().toString() : diff.abs().toStringAsFixed(1);
    return '$hours ${diff.abs() == 1 ? 'hour' : 'hours'} ${diff > 0 ? 'ahead of' : 'behind'} you';
  }
}

class _CityCard extends StatelessWidget {
  const _CityCard({
    required this.me,
    required this.title,
    required this.city,
    required this.time,
    required this.weather,
    this.loading = false,
    this.onTap,
  });

  final bool me;
  final String title;
  final String city;
  final DateTime? time;
  final Weather? weather;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Glass(
      radius: 24,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PersonAvatar(me: me, size: 30),
              const SizedBox(width: 8),
              Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall)),
              if (onTap != null) Icon(Icons.edit_rounded, size: 15, color: d.faint),
            ],
          ),
          const SizedBox(height: 12),
          Text(time == null ? '--:--' : clock(time!), style: context.tt.headlineSmall?.copyWith(fontSize: 25)),
          Text(
            city.isEmpty ? (onTap == null ? 'City not set yet' : 'Set a city') : city,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.tt.bodySmall?.copyWith(color: city.isEmpty && onTap != null ? d.primary : null),
          ),
          const SizedBox(height: 10),
          if (weather == null)
            SizedBox(
              height: 22,
              child: loading ? const Align(alignment: Alignment.centerLeft, child: Shimmer(width: 104, height: 12)) : null,
            )
          else
            Row(
              children: [
                Icon(weather!.icon, size: 19, color: d.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${weather!.temp.round()}° ${weather!.label}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.tt.labelMedium,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final a = Offset(26, size.height - 14);
    final b = Offset(size.width - 26, size.height - 14);
    final control = Offset(size.width / 2, -size.height * 0.55);
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..quadraticBezierTo(control.dx, control.dy, b.dx, b.dy);
    final metric = path.computeMetrics().first;
    final dash = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    const step = 12.0;
    final shift = t * step * 2;
    for (var distance = shift % (step * 2) - step * 2; distance < metric.length; distance += step * 2) {
      final start = math.max(0.0, distance);
      final end = math.min(metric.length, distance + step);
      if (end > start) canvas.drawPath(metric.extractPath(start, end), dash);
    }
    final dot = Paint()..color = Colors.white;
    canvas.drawCircle(a, 7, dot);
    canvas.drawCircle(b, 7, dot);
    canvas.drawCircle(a, 13, Paint()..color = Colors.white.withValues(alpha: 0.25));
    canvas.drawCircle(b, 13, Paint()..color = Colors.white.withValues(alpha: 0.25));
    final tangent = metric.getTangentForOffset(metric.length * (0.08 + 0.84 * t));
    if (tangent != null) {
      canvas
        ..save()
        ..translate(tangent.position.dx, tangent.position.dy)
        ..rotate(-tangent.angle);
      final heart = Path()
        ..moveTo(0, 6)
        ..cubicTo(-12, -3, -6, -11, 0, -4)
        ..cubicTo(6, -11, 12, -3, 0, 6)
        ..close();
      canvas
        ..drawPath(heart, Paint()..color = Colors.white)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.t != t;
}

class _CitySearch extends StatefulWidget {
  const _CitySearch();

  @override
  State<_CitySearch> createState() => _CitySearchState();
}

class _CitySearchState extends State<_CitySearch> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<GeoPlace> _results = const [];
  bool _busy = false;
  bool _searched = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      if (value.trim().length < 2) return;
      setState(() => _busy = true);
      final found = await Geo.cities(value);
      if (!mounted) return;
      setState(() {
        _results = found;
        _busy = false;
        _searched = true;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppField(
          controller: _query,
          hint: 'Search a city',
          icon: Icons.search_rounded,
          autofocus: true,
          onChanged: _onChanged,
          capitalization: TextCapitalization.words,
        ),
        const SizedBox(height: 10),
        if (_busy) Padding(padding: const EdgeInsets.all(18), child: Center(child: Dots(color: d.primary))),
        if (!_busy && _searched && _results.isEmpty)
          Padding(
            padding: const EdgeInsets.all(18),
            child: Text('No city found', textAlign: TextAlign.center, style: context.tt.bodySmall),
          ),
        for (final r in _results)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Tile(
              title: r.name,
              subtitle: r.detail,
              leading: const IconBubble(Icons.location_city_rounded, size: 40),
              padding: const EdgeInsets.all(11),
              onTap: () => Navigator.of(context).pop(r),
            ),
          ),
        const SizedBox(height: 6),
      ],
    );
  }
}
