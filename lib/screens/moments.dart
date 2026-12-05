import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../services/media.dart';
import '../ui/glass.dart';
import '../ui/motion.dart';
import '../ui/parts.dart';
import '../ui/theme.dart';
import 'bucket.dart';
import 'lock.dart';
import 'places.dart';

class MomentsTab extends StatelessWidget {
  const MomentsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<Nav>();
    final map = context.feature('map');
    final picked = nav.sub[Nav.moments] ?? 0;
    final section = picked == 1 && !map ? 0 : picked;
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: section == 1 ? 1100 : 760),
          child: Column(
            children: [
              const TabHeader(title: 'Moments', subtitle: 'Your story so far'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Segmented<int>(
                  options: [(0, 'Timeline'), if (map) (1, 'Places'), (2, 'Bucket list')],
                  value: section,
                  onChanged: (v) => nav.setSection(Nav.moments, v),
                ),
              ),
              Expanded(
                child: switch (section) {
                  1 => const PlacesView(),
                  2 => const BucketView(),
                  _ => const _Timeline(),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool> ensureVault(BuildContext context) async {
  final store = context.read<Store>();
  if (store.vaultOpen) return true;
  if (!store.hasPasscode) {
    final code = await newPasscode(context);
    if (code == null) return false;
    store.setPasscode(code);
    store.openVault(true);
    return true;
  }
  final ok = await askPasscode(context, title: 'Open the vault');
  if (ok) store.openVault(true);
  return ok;
}

class _Timeline extends StatelessWidget {
  const _Timeline();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final vault = context.feature('vault');
    final vaultOpen = vault && store.vaultOpen;
    final open = store.moments();
    final locked = store.all(Kind.moment).where((m) => m.b('locked')).toList()
      ..sort((a, b) => (b.date ?? b.createdAt).compareTo(a.date ?? a.createdAt));
    final rows = <Widget>[];

    if (vault) {
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Glass(
            radius: 22,
            padding: const EdgeInsets.all(14),
            gradient: store.vaultOpen ? d.wash : null,
            onTap: () async {
              if (store.vaultOpen) {
                store.openVault(false);
              } else {
                await ensureVault(context);
              }
            },
            child: Row(
              children: [
                IconBubble(
                  store.vaultOpen ? Icons.lock_open_rounded : Icons.lock_rounded,
                  size: 42,
                  solid: store.vaultOpen,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Private vault', style: context.tt.titleSmall?.copyWith(fontSize: 15)),
                      Text(
                        store.vaultOpen
                            ? 'Open. Tap to lock.'
                            : '${locked.length} locked ${locked.length == 1 ? 'moment' : 'moments'}',
                        style: context.tt.bodySmall,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: d.faint),
              ],
            ),
          ),
        ),
      );
    }

    if (vaultOpen) {
      if (locked.isEmpty) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 14, left: 4),
            child: Text('Nothing in the vault yet', style: context.tt.bodySmall),
          ),
        );
      }
      for (final m in locked) {
        rows.add(Padding(padding: const EdgeInsets.only(bottom: 14), child: _MomentCard(item: m)));
      }
    }

    if (open.isEmpty && !vaultOpen) {
      rows.add(
        EmptyState(
          icon: Icons.photo_camera_rounded,
          title: 'Save your first moment together',
          action: 'Add a moment',
          onAction: () => editMoment(context),
        ),
      );
    }

    String? month;
    var index = 0;
    for (final m in open) {
      final label = monthYear(m.date ?? m.createdAt);
      if (label != month) {
        month = label;
        rows.add(SectionTitle(label, padding: const EdgeInsets.fromLTRB(4, 8, 0, 10)));
      }
      rows.add(
        Entrance(
          index: index++,
          child: Padding(padding: const EdgeInsets.only(bottom: 14), child: _MomentCard(item: m)),
        ),
      );
    }

    return Stack(
      children: [
        ListView(padding: EdgeInsets.fromLTRB(16, 2, 16, bottomGap(context) + 56), children: rows),
        Positioned(
          right: 18,
          bottom: bottomGap(context) - 14,
          child: AddFab(label: 'Add moment', onTap: () => editMoment(context)),
        ),
      ],
    );
  }
}

class _MomentCard extends StatelessWidget {
  const _MomentCard({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final store = context.read<Store>();
    final photos = item.photos;
    final date = item.date ?? item.createdAt;
    return Glass(
      radius: 26,
      padding: EdgeInsets.zero,
      onTap: () => open(context, MomentPage(id: item.id)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (photos.isNotEmpty)
              AspectRatio(
                aspectRatio: 16 / 10,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(tag: 'moment-${item.id}', child: Photo(photos.first)),
                    if (photos.length > 1)
                      Positioned(
                        right: 12,
                        top: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.collections_rounded, size: 13, color: Colors.white),
                              const SizedBox(width: 5),
                              Text(
                                '${photos.length}',
                                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (photos.isEmpty) ...[
                    IconBubble(item.b('locked') ? Icons.lock_rounded : Icons.auto_awesome_rounded, size: 44, solid: true),
                    const SizedBox(width: 14),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleMedium),
                        if (item.text.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            item.text,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: context.tt.bodyMedium?.copyWith(color: d.muted),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            Tag(longDate(date), color: d.muted, icon: Icons.event_rounded),
                            if (item.s('place').isNotEmpty) Tag(item.s('place'), icon: Icons.place_rounded),
                            if (item.b('locked')) Tag('Vault', color: d.muted, icon: Icons.lock_rounded),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconBtn(
                    icon: item.b('fav') ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    tooltip: item.b('fav') ? 'Remove favourite' : 'Favourite',
                    size: 38,
                    color: item.b('fav') ? d.primary : d.faint,
                    onTap: () => store.update(item, {'fav': !item.b('fav')}),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MomentPage extends StatefulWidget {
  const MomentPage({super.key, required this.id});

  final String id;

  @override
  State<MomentPage> createState() => _MomentPageState();
}

class _MomentPageState extends State<MomentPage> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final d = context.d;
    final item = store.find(widget.id);
    if (item == null) return const Screen(title: 'Moment', child: SizedBox.shrink());
    final photos = item.photos;
    final date = item.date ?? item.createdAt;
    return Screen(
      title: longDate(date),
      actions: [
        IconBtn(
          icon: item.b('fav') ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          tooltip: 'Favourite',
          color: item.b('fav') ? d.primary : null,
          onTap: () => store.update(item, {'fav': !item.b('fav')}),
        ),
        IconBtn(icon: Icons.edit_rounded, tooltip: 'Edit', onTap: () => editMoment(context, item: item)),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
        children: [
          if (photos.isNotEmpty) ...[
            AspectRatio(
              aspectRatio: 4 / 3.4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: PageView.builder(
                  itemCount: photos.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) => i == 0
                      ? Hero(tag: 'moment-${item.id}', child: Photo(photos[i]))
                      : Photo(photos[i]),
                ),
              ),
            ),
            if (photos.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < photos.length; i++)
                      AnimatedContainer(
                        duration: Motion.fast,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _page ? 18 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: i == _page ? d.primary : d.line,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
          ],
          Text(item.title, style: Fonts.display(size: 40, color: d.ink, height: 1.1)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Tag('${weekday(date)}, ${longDate(date)}', color: d.muted, icon: Icons.event_rounded),
              Tag(inDays(daysBetween(DateTime.now(), date)), color: d.muted),
              if (item.s('place').isNotEmpty) Tag(item.s('place'), icon: Icons.place_rounded),
              if (item.b('locked')) Tag('Vault', color: d.muted, icon: Icons.lock_rounded),
            ],
          ),
          if (item.text.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(item.text, style: context.tt.bodyLarge?.copyWith(height: 1.6)),
          ],
          const SizedBox(height: 22),
          Row(
            children: [
              PersonAvatar(me: store.isMine(item), size: 26),
              const SizedBox(width: 9),
              Text('Added by ${store.nameOf(item.author)}', style: context.tt.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> editMoment(BuildContext context, {Item? item}) => showSheet<void>(
  context,
  title: item == null ? 'New moment' : 'Edit moment',
  builder: (_) => _MomentForm(item: item),
);

class _MomentForm extends StatefulWidget {
  const _MomentForm({this.item});

  final Item? item;

  @override
  State<_MomentForm> createState() => _MomentFormState();
}

class _MomentFormState extends State<_MomentForm> {
  late final _title = TextEditingController(text: widget.item?.title ?? '');
  late final _text = TextEditingController(text: widget.item?.text ?? '');
  late final _place = TextEditingController(text: widget.item?.s('place') ?? '');
  late DateTime _date = widget.item?.date ?? DateTime.now();
  late List<String> _photos = [...?widget.item?.photos];
  late bool _fav = widget.item?.b('fav') ?? false;
  late bool _locked = widget.item?.b('locked') ?? false;
  bool _picking = false;

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    _place.dispose();
    super.dispose();
  }

  Future<void> _addPhotos({bool camera = false}) async {
    setState(() => _picking = true);
    final ids = await context.read<Media>().pick(camera: camera);
    if (!mounted) return;
    setState(() {
      _picking = false;
      _photos = [..._photos, ...ids].take(8).toList();
    });
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      toast(context, 'Give this moment a title');
      return;
    }
    final store = context.read<Store>();
    final data = <String, dynamic>{
      'title': title,
      'text': _text.text.trim(),
      'place': _place.text.trim(),
      'date': isoDay(_date),
      'photos': _photos,
      'fav': _fav,
      'locked': _locked,
    };
    if (widget.item == null) {
      store.add(Kind.moment, data, at: _date);
    } else {
      store.update(widget.item!, data);
    }
    Haptic.success();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final d = context.d;
    final store = context.read<Store>();
    final media = context.read<Media>();
    final item = widget.item;
    final places = store.sorted(Kind.place).take(8).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppField(controller: _title, hint: 'Our first trip', icon: Icons.auto_awesome_rounded, autofocus: item == null),
        const SizedBox(height: 12),
        AppField(controller: _text, hint: 'What happened?', maxLines: 6, minLines: 3),
        const SizedBox(height: 12),
        SizedBox(
          height: 86,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Tap(
                radius: 18,
                onTap: _picking ? null : _addPhotos,
                child: Container(
                  width: 86,
                  decoration: BoxDecoration(
                    color: d.tint,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: d.primary.withValues(alpha: 0.3)),
                  ),
                  child: _picking
                      ? Center(child: Dots(color: d.primary))
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_photo_alternate_rounded, color: d.primary),
                            const SizedBox(height: 4),
                            Text('Photos', style: context.tt.labelSmall?.copyWith(color: d.primary)),
                          ],
                        ),
                ),
              ),
              if (media.hasCamera)
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: Tap(
                    radius: 18,
                    onTap: _picking ? null : () => _addPhotos(camera: true),
                    child: Container(
                      width: 86,
                      decoration: BoxDecoration(
                        color: d.field,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: d.line),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.photo_camera_rounded, color: d.muted),
                          const SizedBox(height: 4),
                          Text('Camera', style: context.tt.labelSmall?.copyWith(color: d.muted)),
                        ],
                      ),
                    ),
                  ),
                ),
              for (final id in _photos)
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: SizedBox(
                    width: 86,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Photo(id, radius: 18),
                        Positioned(
                          right: 4,
                          top: 4,
                          child: Tap(
                            radius: 99,
                            onTap: () => setState(() => _photos = _photos.where((p) => p != id).toList()),
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), shape: BoxShape.circle),
                              child: const Icon(Icons.close_rounded, size: 15, color: Colors.white),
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
        const SizedBox(height: 12),
        PickerTile(
          icon: Icons.event_rounded,
          label: 'When',
          value: longDate(_date),
          onTap: () async {
            final picked = await pickDate(context, initial: _date, last: DateTime.now());
            if (picked != null) setState(() => _date = picked);
          },
        ),
        const SizedBox(height: 10),
        AppField(controller: _place, hint: 'Where (optional)', icon: Icons.place_rounded),
        if (places.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: places.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) => Pill(
                label: places[i].title,
                height: 34,
                onTap: () => setState(() => _place.text = places[i].title),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        SwitchTile(
          icon: Icons.favorite_rounded,
          label: 'Favourite',
          value: _fav,
          onChanged: (v) => setState(() => _fav = v),
        ),
        if (context.feature('vault')) ...[
          const SizedBox(height: 10),
          SwitchTile(
            icon: Icons.lock_rounded,
            label: 'Keep in the vault',
            subtitle: 'Hidden behind your passcode',
            value: _locked,
            onChanged: (v) async {
              if (v && !await ensureVault(context)) return;
              if (mounted) setState(() => _locked = v);
            },
          ),
        ],
        FormActions(
          onSave: _save,
          onDelete: item == null
              ? null
              : () {
                  final nav = Navigator.of(context);
                  store.remove(item);
                  nav.pop();
                  toast(context, 'Deleted', action: 'Undo', onAction: () => store.restore(item));
                },
        ),
      ],
    );
  }
}
