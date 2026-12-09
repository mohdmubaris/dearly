import 'dart:async';

import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/hints.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../services/geo.dart';
import '../ui/anim.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import 'days.dart' show editDay;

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
    final picked = await showSheet<GeoPlace>(
      context,
      title: mine ? 'Your city' : '${store.partnerFirst}\'s city',
      subtitle: 'Used for the clock and the weather. Only the city is shared.',
      builder: (_) => const _CitySearch(),
    );
    if (picked == null || !mounted) return;
    final target = mine ? store.profile : store.ensurePartnerProfile();
    store.update(target, {'city': picked.name, 'lat': picked.point.latitude, 'lng': picked.point.longitude});
    await _refresh();
  }

  static Upcoming? _nextVisit(Store store) {
    for (final u in store.upcomingDays()) {
      if (u.type == 'reunion' || u.type == 'trip') return u;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final me = store.profile;
    final them = store.partnerProfile;
    final name = store.partnerFirst;
    final theirTime = partnerClock(store);
    final both = me.hasLocation && them != null && them.hasLocation;
    final km = both ? Geo.km(LatLng(me.lat!, me.lng!), LatLng(them.lat!, them.lng!)) : null;
    final reunion = _nextVisit(store);
    final canSetTheirs = !store.paired;

    return AppPage(
      title: 'Long distance',
      intro: 'Both clocks, the weather where you each are, and the countdown to your next visit.',
      children: [
        FadeIn(
          child: _Distance(km: km, miles: _miles, name: name, onUnit: (m) => setState(() => _miles = m)),
        ),
        Section(
          title: 'Where you each are',
          subtitle: 'Tap a city to change it. Only the city is shared, never your live location.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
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
              if (theirTime != null) ...[
                const SizedBox(height: 12),
                RowGroup(
                  children: [
                    RowItem(
                      icon: theirTime.hour >= 6 && theirTime.hour < 19 ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined,
                      title: _moment(theirTime, name),
                      subtitle: _gap(store) ?? 'Based on the city $name is in',
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        Section(
          title: 'Next visit',
          subtitle: 'Count down the days until you see each other',
          child: reunion == null
              ? Panel(
                  padding: EdgeInsets.zero,
                  child: EmptyState(
                    icon: Icons.flight_takeoff_rounded,
                    title: 'No visit planned yet',
                    message: 'Add the day you will see $name next, and watch the days count down.',
                    action: 'Plan the next visit',
                    onAction: () => editDay(context, type: 'reunion'),
                  ),
                )
              : _Visit(
                  visit: reunion,
                  onTap: reunion.item == null ? null : () => editDay(context, item: reunion.item),
                ),
        ),
        if (context.feature('taps'))
          Section(
            title: 'Reach out',
            subtitle: store.paired ? '$name gets it on their phone right away.' : 'One tap. $name sees it once you are paired.',
            child: _Pings(store: store, name: name),
          ),
      ],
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
    if (diff == 0) return 'Same time zone as you';
    final hours = diff.abs() == diff.abs().roundToDouble() ? diff.abs().round().toString() : diff.abs().toStringAsFixed(1);
    return '$hours ${diff.abs() == 1 ? 'hour' : 'hours'} ${diff > 0 ? 'ahead of' : 'behind'} you';
  }
}

class _Distance extends StatelessWidget {
  const _Distance({required this.km, required this.miles, required this.name, required this.onUnit});

  final double? km;
  final bool miles;
  final String name;
  final ValueChanged<bool> onUnit;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final km = this.km;
    return Panel(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const PersonAvatar(me: true, size: 36),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      Expanded(child: Container(height: 2, color: c.line)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Icon(Icons.flight_rounded, color: c.accent, size: 20),
                      ),
                      Expanded(child: Container(height: 2, color: c.line)),
                    ],
                  ),
                ),
              ),
              const PersonAvatar(me: false, size: 36),
            ],
          ),
          const SizedBox(height: 16),
          if (km == null) ...[
            Text('Add both cities', textAlign: TextAlign.center, style: context.tt.titleLarge),
            const SizedBox(height: 4),
            Text('Pick a city for you and for $name below to see how far apart you are.', textAlign: TextAlign.center, style: context.tt.bodySmall),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: CountUp(
                      value: (miles ? km * 0.621371 : km).round(),
                      style: context.tt.headlineLarge?.copyWith(fontSize: 48, height: 1, letterSpacing: -1.5),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(miles ? 'miles' : 'km', style: context.tt.titleMedium?.copyWith(color: c.muted)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              km < 30 ? 'You are in the same area' : 'between you and $name',
              textAlign: TextAlign.center,
              style: context.tt.bodyMedium?.copyWith(color: c.muted),
            ),
            const SizedBox(height: 16),
            Center(
              child: SizedBox(
                width: 240,
                child: Segments<bool>(items: const [(false, 'Kilometres'), (true, 'Miles')], value: miles, onChanged: onUnit),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CityCard extends StatelessWidget {
  const _CityCard({required this.me, required this.title, required this.city, required this.time, required this.weather, this.loading = false, this.onTap});

  final bool me;
  final String title;
  final String city;
  final DateTime? time;
  final Weather? weather;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final empty = city.isEmpty;
    final weather = this.weather;
    final card = Panel(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PersonAvatar(me: me, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
              ),
              if (onTap != null) Icon(Icons.edit_outlined, size: 16, color: c.faint),
            ],
          ),
          const SizedBox(height: 12),
          Text(time == null ? '--:--' : clock(time!), style: context.tt.headlineSmall),
          const SizedBox(height: 2),
          Text(
            empty ? (onTap == null ? 'No city yet' : 'Set a city') : city,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.tt.bodySmall?.copyWith(color: empty && onTap != null ? c.accent : null, fontWeight: empty && onTap != null ? FontWeight.w700 : null),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 22,
            child: weather != null
                ? Row(
                    children: [
                      Icon(weather.icon, size: 18, color: c.accent),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('${weather.temp.round()}° ${weather.label}', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.labelMedium),
                      ),
                    ],
                  )
                : loading
                ? const Align(alignment: Alignment.centerLeft, child: Skeleton(width: 96, height: 12))
                : null,
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return Semantics(button: true, label: me ? 'Change your city' : 'Change the city for $title', child: card);
  }
}

class _Visit extends StatelessWidget {
  const _Visit({required this.visit, this.onTap});

  final Upcoming visit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final left = visit.daysLeft;
    return Panel(
      onTap: onTap,
      child: Row(
        children: [
          Ring(
            progress: 1 - (left / 120).clamp(0.0, 1.0),
            size: 72,
            stroke: 7,
            child: left == 0
                ? Icon(Icons.celebration_rounded, color: c.accent, size: 26)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$left', style: context.tt.titleLarge?.copyWith(height: 1, fontSize: 22)),
                      Text(left == 1 ? 'day' : 'days', style: context.tt.bodySmall?.copyWith(fontSize: 11)),
                    ],
                  ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  left == 0 ? 'Today' : 'Coming up ${inDays(left).toLowerCase()}',
                  style: context.tt.labelMedium?.copyWith(color: c.accent, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(visit.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium),
                const SizedBox(height: 2),
                Text('${weekday(visit.date)}, ${longDate(visit.date)}', style: context.tt.bodySmall),
                if (onTap != null) ...[const SizedBox(height: 2), Text('Tap to change the date', style: context.tt.bodySmall?.copyWith(color: c.faint))],
              ],
            ),
          ),
          if (onTap != null) Icon(Icons.chevron_right_rounded, color: c.faint),
        ],
      ),
    );
  }
}

class _Pings extends StatelessWidget {
  const _Pings({required this.store, required this.name});

  final Store store;
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final list = pings.take(4).toList();
    return Row(
      children: [
        for (var i = 0; i < list.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Builder(
              builder: (button) => Semantics(
                button: true,
                label: 'Send ${list[i].label.toLowerCase()} to $name',
                excludeSemantics: true,
                child: Pressable(
                  radius: 14,
                  onTap: () {
                    store.sendPing(list[i].id);
                    Haptic.success();
                    Celebrate.hearts(button, origin: Celebrate.centerOf(button), icon: list[i].icon);
                    toast(context, '${list[i].label} sent to $name');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(14)),
                    child: Column(
                      children: [
                        Icon(list[i].icon, color: c.accent, size: 24),
                        const SizedBox(height: 6),
                        Text(
                          list[i].hint.isEmpty ? list[i].label : list[i].hint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.tt.labelMedium?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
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
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      InputField(
        controller: _query,
        hint: 'Search for a city',
        help: _searched ? null : 'Type at least two letters',
        icon: Icons.search_rounded,
        autofocus: true,
        onChanged: _onChanged,
        capitalization: TextCapitalization.words,
      ),
      const SizedBox(height: 12),
      if (_busy)
        const Padding(
          padding: EdgeInsets.all(18),
          child: Center(child: Loader()),
        ),
      if (!_busy && _searched && _results.isEmpty)
        Padding(
          padding: const EdgeInsets.all(18),
          child: Text('No city found. Check the spelling and try again.', textAlign: TextAlign.center, style: context.tt.bodySmall),
        ),
      if (!_busy && _results.isNotEmpty)
        RowGroup(
          children: [
            for (final r in _results) RowItem(icon: Icons.location_city_rounded, title: r.name, subtitle: r.detail, onTap: () => Navigator.of(context).pop(r)),
          ],
        ),
    ],
  );
}
