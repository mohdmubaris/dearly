import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/config.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../services/geo.dart';
import '../ui/glass.dart';
import '../ui/motion.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';

class MapTiles extends StatelessWidget {
  const MapTiles({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = context.d.dark;
    final own = dark && AppConfig.tilesDark.isNotEmpty;
    return TileLayer(
      urlTemplate: own ? AppConfig.tilesDark : AppConfig.tilesLight,
      userAgentPackageName: 'app.dearly.dearly',
      maxNativeZoom: 19,
      tileBuilder: dark && !own ? darkModeTileBuilder : null,
    );
  }
}

class MapCredit extends StatelessWidget {
  const MapCredit({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(color: context.d.bg2.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(8)),
    child: Text(AppConfig.tileCredit, style: TextStyle(fontSize: 9.5, color: context.d.muted, fontWeight: FontWeight.w600)),
  );
}

class _Pin extends StatelessWidget {
  const _Pin({required this.icon, this.selected = false});

  final IconData icon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return AnimatedScale(
      scale: selected ? 1.22 : 1,
      alignment: Alignment.bottomCenter,
      duration: Motion.medium,
      curve: Motion.spring,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: d.gradient,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: [
                BoxShadow(color: d.primary.withValues(alpha: 0.45), blurRadius: 12, offset: const Offset(0, 5)),
              ],
            ),
            child: Icon(icon, size: 18, color: Colors.white),
          ),
          Container(width: 3, height: 8, color: Colors.white),
        ],
      ),
    );
  }
}

class PlacesView extends StatefulWidget {
  const PlacesView({super.key});

  @override
  State<PlacesView> createState() => _PlacesViewState();
}

class _PlacesViewState extends State<PlacesView> {
  final _map = MapController();
  String? _type;
  String? _selected;

  void _focus(Item place) {
    setState(() => _selected = place.id);
    _map.move(LatLng(place.lat!, place.lng!), _map.camera.zoom < 11 ? 13 : _map.camera.zoom);
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final all = store.sorted(Kind.place).where((p) => p.hasLocation).toList();
    final shown = all.where((p) => _type == null || p.type == _type).toList();
    final points = [for (final p in shown) LatLng(p.lat!, p.lng!)];
    final bottom = bottomGap(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, context.wide ? 24 : bottom - 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            Positioned.fill(
              child: FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: points.isEmpty ? const LatLng(24, 20) : points.first,
                  initialZoom: points.isEmpty ? 2 : 12,
                  initialCameraFit: points.length > 1
                      ? CameraFit.coordinates(
                          coordinates: points,
                          padding: const EdgeInsets.fromLTRB(50, 90, 50, 150),
                          maxZoom: 14,
                        )
                      : null,
                  minZoom: 2,
                  maxZoom: 18,
                  backgroundColor: context.d.bg2,
                  interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                  onTap: (_, _) => setState(() => _selected = null),
                ),
                children: [
                  const MapTiles(),
                  MarkerLayer(
                    markers: [
                      for (final p in shown)
                        Marker(
                          point: LatLng(p.lat!, p.lng!),
                          width: 56,
                          height: 62,
                          alignment: Alignment.topCenter,
                          child: GestureDetector(
                            onTap: () => _focus(p),
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: _Pin(icon: choiceOf(placeTypes, p.type).icon, selected: p.id == _selected),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              top: 12,
              child: SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _chip(context, null, 'All ${all.length}', Icons.public_rounded),
                    for (final t in placeTypes) _chip(context, t.id, t.label, t.icon),
                  ],
                ),
              ),
            ),
            const Positioned(left: 10, bottom: 8, child: MapCredit()),
            if (shown.isEmpty)
              Center(
                child: Glass(
                  strong: true,
                  radius: 24,
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const IconBubble(Icons.place_rounded, size: 52),
                      const SizedBox(height: 12),
                      Text('Pin the places that matter', style: context.tt.titleMedium),
                    ],
                  ),
                ),
              ),
            if (shown.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 26,
                child: SizedBox(
                  height: 84,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(12, 0, 150, 0),
                    itemCount: shown.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final p = shown[i];
                      final selected = p.id == _selected;
                      return SizedBox(
                        width: 236,
                        child: Glass(
                          strong: true,
                          radius: 20,
                          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
                          borderColor: selected ? context.d.primary : null,
                          onTap: () => _focus(p),
                          child: Row(
                            children: [
                              IconBubble(choiceOf(placeTypes, p.type).icon, size: 40, solid: selected),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
                                    Text(
                                      p.s('note').isEmpty ? choiceOf(placeTypes, p.type).label : p.s('note'),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.tt.bodySmall?.copyWith(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              IconBtn(
                                icon: Icons.edit_rounded,
                                tooltip: 'Edit place',
                                size: 34,
                                onTap: () => editPlace(context, item: p),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            Positioned(
              right: 12,
              bottom: shown.isEmpty ? 16 : 42,
              child: AddFab(label: 'Add place', icon: Icons.add_location_alt_rounded, onTap: () => editPlace(context)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String? id, String label, IconData icon) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Tap(
      radius: 99,
      onTap: () => setState(() {
        _type = id;
        _selected = null;
      }),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: _type == id ? null : context.d.glassStrong,
          gradient: _type == id ? context.d.gradient : null,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: _type == id ? Colors.transparent : context.d.stroke),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: _type == id ? Colors.white : context.d.primary),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _type == id ? Colors.white : context.d.ink,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> editPlace(BuildContext context, {Item? item}) => showSheet<void>(
  context,
  title: item == null ? 'New place' : 'Edit place',
  builder: (_) => _PlaceForm(item: item),
);

class _PlaceForm extends StatefulWidget {
  const _PlaceForm({this.item});

  final Item? item;

  @override
  State<_PlaceForm> createState() => _PlaceFormState();
}

class _PlaceFormState extends State<_PlaceForm> {
  late final _title = TextEditingController(text: widget.item?.title ?? '');
  late final _note = TextEditingController(text: widget.item?.s('note') ?? '');
  late String _type = widget.item?.type.isNotEmpty == true ? widget.item!.type : 'memory';
  late LatLng? _point = widget.item?.hasLocation == true ? LatLng(widget.item!.lat!, widget.item!.lng!) : null;
  late DateTime? _date = widget.item?.date;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await Navigator.of(
      context,
    ).push<GeoPlace>(MaterialPageRoute(builder: (_) => LocationPicker(initial: _point)));
    if (picked == null || !mounted) return;
    setState(() {
      _point = picked.point;
      if (_title.text.trim().isEmpty && picked.name.isNotEmpty) _title.text = picked.name;
    });
  }

  void _save() {
    final title = _title.text.trim();
    final point = _point;
    if (title.isEmpty || point == null) {
      toast(context, title.isEmpty ? 'Name this place' : 'Choose where it is');
      return;
    }
    final store = context.read<Store>();
    final data = <String, dynamic>{
      'title': title,
      'type': _type,
      'note': _note.text.trim(),
      'lat': point.latitude,
      'lng': point.longitude,
      'date': _date == null ? null : isoDay(_date!),
    };
    if (widget.item == null) {
      store.add(Kind.place, data..removeWhere((_, v) => v == null));
    } else {
      store.update(widget.item!, data);
    }
    Haptic.success();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final item = widget.item;
    final point = _point;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppField(controller: _title, hint: 'Where we met', icon: Icons.place_rounded),
        const SizedBox(height: 14),
        ChoiceRow(choices: placeTypes, value: _type, onChanged: (v) => setState(() => _type = v)),
        const SizedBox(height: 14),
        PickerTile(
          icon: Icons.my_location_rounded,
          label: 'Location',
          value: point == null
              ? 'Choose on map'
              : '${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}',
          onTap: _pick,
        ),
        const SizedBox(height: 10),
        PickerTile(
          icon: Icons.event_rounded,
          label: 'Date',
          value: _date == null ? 'Optional' : longDate(_date!),
          onClear: _date == null ? null : () => setState(() => _date = null),
          onTap: () async {
            final picked = await pickDate(context, initial: _date);
            if (picked != null) setState(() => _date = picked);
          },
        ),
        const SizedBox(height: 10),
        AppField(controller: _note, hint: 'Why it matters (optional)', icon: Icons.notes_rounded, maxLines: 3, minLines: 1),
        FormActions(
          onSave: _save,
          onDelete: item == null
              ? null
              : () {
                  store.remove(item);
                  Navigator.of(context).pop();
                  toast(context, 'Deleted', action: 'Undo', onAction: () => store.restore(item));
                },
        ),
      ],
    );
  }
}

class LocationPicker extends StatefulWidget {
  const LocationPicker({super.key, this.initial});

  final LatLng? initial;

  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  final _map = MapController();
  final _search = TextEditingController();
  Timer? _debounce;
  List<GeoPlace> _results = const [];
  bool _searching = false;
  bool _locating = false;
  String _name = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _map.dispose();
    super.dispose();
  }

  void _onQuery(String value) {
    _debounce?.cancel();
    if (value.trim().length < 3) {
      setState(() => _results = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 600), () async {
      setState(() => _searching = true);
      final found = await Geo.places(value);
      if (!mounted) return;
      setState(() {
        _results = found;
        _searching = false;
      });
    });
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    final here = await Geo.current();
    if (!mounted) return;
    setState(() => _locating = false);
    if (here == null) {
      toast(context, 'Location is off or not allowed');
      return;
    }
    _map.move(here, 16);
  }

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    return Screen(
      title: 'Choose the spot',
      maxWidth: 900,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(
          children: [
            AppField(
              controller: _search,
              hint: 'Search a place or address',
              icon: Icons.search_rounded,
              onChanged: _onQuery,
              action: TextInputAction.search,
              suffix: _searching
                  ? Padding(padding: const EdgeInsets.all(14), child: Dots(color: d.primary, size: 5))
                  : null,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: FlutterMap(
                        mapController: _map,
                        options: MapOptions(
                          initialCenter: widget.initial ?? const LatLng(24, 20),
                          initialZoom: widget.initial == null ? 2 : 15,
                          minZoom: 2,
                          maxZoom: 18,
                          backgroundColor: d.bg2,
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                          ),
                        ),
                        children: const [MapTiles()],
                      ),
                    ),
                    IgnorePointer(
                      child: Center(
                        child: Transform.translate(
                          offset: const Offset(0, -22),
                          child: Floaty(
                            distance: 3,
                            seconds: 2,
                            child: Icon(Icons.place_rounded, size: 48, color: d.primary),
                          ),
                        ),
                      ),
                    ),
                    const Positioned(left: 10, bottom: 8, child: MapCredit()),
                    if (_results.isNotEmpty)
                      Positioned(
                        left: 10,
                        right: 10,
                        top: 10,
                        child: Glass(
                          strong: true,
                          radius: 20,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final r in _results.take(5))
                                Tap(
                                  radius: 12,
                                  onTap: () {
                                    FocusScope.of(context).unfocus();
                                    setState(() {
                                      _results = const [];
                                      _name = r.name;
                                    });
                                    _map.move(r.point, 16);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                                    child: Row(
                                      children: [
                                        Icon(Icons.place_outlined, size: 18, color: d.primary),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
                                              Text(
                                                r.detail,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: context.tt.bodySmall?.copyWith(fontSize: 12),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                IconBtn(
                  icon: _locating ? Icons.hourglass_top_rounded : Icons.my_location_rounded,
                  tooltip: 'Use my location',
                  size: 54,
                  onTap: _locating ? null : _locate,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    label: 'Use this spot',
                    icon: Icons.check_rounded,
                    onPressed: () => Navigator.of(context).pop(GeoPlace(_name, '', _map.camera.center)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
