import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/config.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../services/geo.dart';
import '../ui/anim.dart';
import '../ui/kit.dart';
import '../ui/style.dart';

class MapTiles extends StatelessWidget {
  const MapTiles({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = context.c.dark;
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
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: c.surface.withValues(alpha: 0.85), borderRadius: BorderRadius.circular(8)),
      child: Text(
        AppConfig.tileCredit,
        style: TextStyle(fontSize: 10, color: c.muted, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.icon, required this.label, this.selected = false});

  final IconData icon;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final size = selected ? 44.0 : 34.0;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: Motion.fast,
        curve: Motion.curve,
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: c.accent,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Icon(icon, size: size * 0.48, color: Colors.white),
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
  static const _cardWidth = 248.0;
  static const _cardHeight = 76.0;
  static const _cardGap = 10.0;
  static const _stripBottom = 28.0;

  final _map = MapController();
  final _strip = ScrollController();
  String? _type;
  String? _selected;

  @override
  void dispose() {
    _map.dispose();
    _strip.dispose();
    super.dispose();
  }

  void _focus(Item place, List<Item> shown) {
    setState(() => _selected = place.id);
    _map.move(LatLng(place.lat!, place.lng!), _map.camera.zoom < 11 ? 13 : _map.camera.zoom);
    final index = shown.indexWhere((p) => p.id == place.id);
    if (index >= 0 && _strip.hasClients) {
      _strip.animateTo(math.min(index * (_cardWidth + _cardGap), _strip.position.maxScrollExtent), duration: Motion.medium, curve: Motion.curve);
    }
  }

  void _filter(String? type) => setState(() {
    _type = type;
    _selected = null;
  });

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final all = store.sorted(Kind.place).where((p) => p.hasLocation).toList();
    final shown = all.where((p) => _type == null || p.type == _type).toList();
    final points = [for (final p in shown) LatLng(p.lat!, p.lng!)];
    final bottom = context.wide ? 24.0 : navGap(context) - 12;
    final radius = BorderRadius.circular(20);

    return Padding(
      padding: EdgeInsets.fromLTRB(pagePad, 0, pagePad, bottom),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: c.sunken, borderRadius: radius),
        foregroundDecoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: c.line),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: points.isEmpty ? const LatLng(24, 20) : points.first,
                  initialZoom: points.isEmpty ? 2 : 12,
                  initialCameraFit: points.length > 1
                      ? CameraFit.coordinates(coordinates: points, padding: const EdgeInsets.fromLTRB(50, 90, 50, 150), maxZoom: 14)
                      : null,
                  minZoom: 2,
                  maxZoom: 18,
                  backgroundColor: c.sunken,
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
                          width: 48,
                          height: 48,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _focus(p, shown),
                            child: Center(
                              child: _Pin(icon: choiceOf(placeTypes, p.type).icon, label: p.title, selected: p.id == _selected),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 12,
              child: SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    Pill(label: 'All places', icon: Icons.public_rounded, selected: _type == null, onTap: () => _filter(null)),
                    for (final t in placeTypes)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Pill(label: t.label, icon: t.icon, selected: _type == t.id, onTap: () => _filter(_type == t.id ? null : t.id)),
                      ),
                  ],
                ),
              ),
            ),
            const Positioned(left: 10, bottom: 6, child: MapCredit()),
            if (shown.isEmpty)
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 64, 20, 32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: _Empty(
                      type: _type,
                      any: all.isNotEmpty,
                      onAdd: () => _openPlaceForm(context, type: _type),
                    ),
                  ),
                ),
              ),
            if (shown.isNotEmpty) ...[
              Positioned(
                right: 12,
                bottom: _stripBottom + _cardHeight + 12,
                child: AddButton(
                  label: 'Add a place',
                  icon: Icons.add_location_alt_rounded,
                  onTap: () => _openPlaceForm(context, type: _type),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: _stripBottom,
                child: SizedBox(
                  height: _cardHeight,
                  child: ListView.separated(
                    controller: _strip,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: shown.length,
                    separatorBuilder: (_, _) => const SizedBox(width: _cardGap),
                    itemBuilder: (context, i) =>
                        _PlaceCard(item: shown[i], width: _cardWidth, selected: shown[i].id == _selected, onTap: () => _focus(shown[i], shown)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.type, required this.any, required this.onAdd});

  final String? type;
  final bool any;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final filtered = any && type != null;
    final choice = type == null ? null : choiceOf(placeTypes, type!);
    return Panel(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconSquare(choice?.icon ?? Icons.place_outlined, size: 52),
          const SizedBox(height: 14),
          Text(filtered ? 'Nothing marked "${choice!.label}" yet' : 'Pin the places that matter', textAlign: TextAlign.center, style: context.tt.titleMedium),
          const SizedBox(height: 6),
          Text(
            filtered
                ? 'Add a place and pick "${choice!.label}" as its type.'
                : 'Where you met, a favourite café, a trip you dream about. Each one gets a pin on this map.',
            textAlign: TextAlign.center,
            style: context.tt.bodyMedium?.copyWith(color: c.muted),
          ),
          const SizedBox(height: 16),
          PrimaryButton(label: 'Add a place', icon: Icons.add_location_alt_rounded, expand: false, onPressed: onAdd),
        ],
      ),
    );
  }
}

class _PlaceCard extends StatelessWidget {
  const _PlaceCard({required this.item, required this.width, required this.selected, required this.onTap});

  final Item item;
  final double width;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final type = choiceOf(placeTypes, item.type);
    final date = item.date;
    final note = item.s('note');
    final line = note.isNotEmpty ? note : (date == null ? type.label : '${type.label} · ${longDate(date)}');
    return SizedBox(
      width: width,
      child: Semantics(
        button: true,
        selected: selected,
        label: 'Show ${item.title} on the map',
        child: Panel(
          radius: 16,
          padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
          borderColor: selected ? c.accent : null,
          onTap: onTap,
          child: Row(
            children: [
              IconSquare(type.icon, size: 40, solid: selected),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
                    const SizedBox(height: 2),
                    Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
                  ],
                ),
              ),
              RoundButton(
                icon: Icons.edit_outlined,
                tooltip: 'Edit place',
                size: 40,
                plain: true,
                color: c.muted,
                onTap: () => editPlace(context, item: item),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> editPlace(BuildContext context, {Item? item}) => _openPlaceForm(context, item: item);

Future<void> _openPlaceForm(BuildContext context, {Item? item, String? type}) {
  final store = context.read<Store>();
  return showSheet<void>(
    context,
    title: item == null ? 'Add a place' : 'Edit place',
    subtitle: store.solo ? 'Only you can see this.' : '${store.partnerFirst} sees it on the map too.',
    builder: (_) => _PlaceForm(item: item, type: type),
  );
}

class _PlaceForm extends StatefulWidget {
  const _PlaceForm({this.item, this.type});

  final Item? item;
  final String? type;

  @override
  State<_PlaceForm> createState() => _PlaceFormState();
}

class _PlaceFormState extends State<_PlaceForm> {
  late final _title = TextEditingController(text: widget.item?.title ?? '');
  late final _note = TextEditingController(text: widget.item?.s('note') ?? '');
  late String _type = widget.item?.type.isNotEmpty == true ? widget.item!.type : (widget.type ?? 'memory');
  late LatLng? _point = widget.item?.hasLocation == true ? LatLng(widget.item!.lat!, widget.item!.lng!) : null;
  late DateTime? _date = widget.item?.date;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await Navigator.of(context).push<GeoPlace>(MaterialPageRoute(builder: (_) => LocationPicker(initial: _point)));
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
      toast(context, title.isEmpty ? 'Give this place a name' : 'Choose where it is on the map');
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
        InputField(controller: _title, label: 'Name', hint: 'Where we met', icon: Icons.place_outlined),
        const FieldLabel('Type of place'),
        ChoicePills(choices: placeTypes, value: _type, onChanged: (v) => setState(() => _type = v)),
        const FieldLabel('Where and when'),
        PickRow(
          icon: Icons.my_location_rounded,
          label: 'Location',
          value: point == null ? 'Choose on the map' : '${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)}',
          onTap: _pick,
        ),
        const SizedBox(height: 10),
        PickRow(
          icon: Icons.event_outlined,
          label: 'Date',
          value: _date == null ? 'Optional' : longDate(_date!),
          onClear: _date == null ? null : () => setState(() => _date = null),
          onTap: () async {
            final picked = await pickDate(context, initial: _date);
            if (picked != null && mounted) setState(() => _date = picked);
          },
        ),
        const SizedBox(height: 18),
        InputField(controller: _note, label: 'Why it matters', hint: 'Optional', icon: Icons.notes_rounded, maxLines: 3, minLines: 1),
        FormActions(
          label: item == null ? 'Save place' : 'Save changes',
          onSave: _save,
          onDelete: item == null
              ? null
              : () {
                  store.remove(item);
                  Navigator.of(context).pop();
                  toast(context, 'Place deleted', action: 'Undo', onAction: () => store.restore(item));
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
  bool _nothing = false;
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
      setState(() {
        _results = const [];
        _nothing = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 600), () async {
      setState(() => _searching = true);
      final found = await Geo.places(value);
      if (!mounted) return;
      setState(() {
        _results = found;
        _nothing = found.isEmpty;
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

  void _choose(GeoPlace place) {
    FocusScope.of(context).unfocus();
    setState(() {
      _results = const [];
      _nothing = false;
      _name = place.name;
    });
    _map.move(place.point, 16);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final radius = BorderRadius.circular(20);
    return AppPage(
      title: 'Choose the spot',
      maxWidth: 900,
      bottom: Row(
        children: [
          RoundButton(
            icon: _locating ? Icons.hourglass_top_rounded : Icons.my_location_rounded,
            tooltip: 'Use my location',
            size: 52,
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
      child: Padding(
        padding: const EdgeInsets.fromLTRB(pagePad, 0, pagePad, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Search for a place, or move the map until the pin sits on the spot.', style: context.tt.bodyMedium?.copyWith(color: c.muted)),
            const SizedBox(height: 12),
            InputField(
              controller: _search,
              hint: 'Search a place or address',
              icon: Icons.search_rounded,
              onChanged: _onQuery,
              action: TextInputAction.search,
              suffix: _searching ? const SizedBox(width: 48, child: Center(child: Loader(size: 5))) : null,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(color: c.sunken, borderRadius: radius),
                foregroundDecoration: BoxDecoration(
                  borderRadius: radius,
                  border: Border.all(color: c.line),
                ),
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
                          backgroundColor: c.sunken,
                          interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                        ),
                        children: const [MapTiles()],
                      ),
                    ),
                    IgnorePointer(
                      child: Center(
                        child: Transform.translate(
                          offset: const Offset(0, -22),
                          child: Icon(Icons.place_rounded, size: 48, color: c.accent),
                        ),
                      ),
                    ),
                    const Positioned(left: 10, bottom: 6, child: MapCredit()),
                    if (_results.isNotEmpty)
                      Positioned(
                        left: 10,
                        right: 10,
                        top: 10,
                        child: RowGroup(
                          children: [
                            for (final r in _results.take(5))
                              RowItem(icon: Icons.place_outlined, title: r.name, subtitle: r.detail, chevron: false, onTap: () => _choose(r)),
                          ],
                        ),
                      )
                    else if (_nothing && !_searching)
                      Positioned(
                        left: 10,
                        right: 10,
                        top: 10,
                        child: Panel(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              Icon(Icons.search_off_rounded, size: 20, color: c.muted),
                              const SizedBox(width: 10),
                              Expanded(child: Text('Nothing found. Try another name, or move the map yourself.', style: context.tt.bodySmall)),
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
    );
  }
}
