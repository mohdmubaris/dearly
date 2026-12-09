import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../app.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../services/cloud.dart';
import '../services/media.dart';
import '../ui/anim.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import 'dreams.dart';
import 'lock.dart';
import 'places.dart';

class MomentsTab extends StatelessWidget {
  const MomentsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<Nav>();
    final map = context.feature('map');
    final vault = context.feature('vault');
    final picked = nav.sub[Nav.moments] ?? 0;
    final section = switch (picked) {
      1 when map => 1,
      3 when vault => 3,
      _ => 0,
    };
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _Header(),
              Padding(
                padding: const EdgeInsets.fromLTRB(pagePad, 0, pagePad, 14),
                child: Segments<int>(
                  items: [(0, 'Timeline'), if (map) (1, 'Places'), if (vault) (3, 'Locked')],
                  value: section,
                  onChanged: (v) => nav.setSection(Nav.moments, v),
                ),
              ),
              Expanded(
                child: switch (section) {
                  1 => const PlacesView(),
                  3 => const _Locked(),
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

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(pagePad, 16, 16, 14),
    child: Row(
      children: [
        if (pushed(context)) ...[
          RoundButton(icon: Icons.arrow_back_rounded, tooltip: 'Back', onTap: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Memories', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.headlineMedium),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'Your moments and places together.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.bodyMedium?.copyWith(color: context.c.muted),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Pill(label: 'Dreams', icon: Icons.auto_awesome_rounded, onTap: () => openDreams(context)),
      ],
    ),
  );
}

class _Scroll extends StatelessWidget {
  const _Scroll({required this.children, this.fab});

  final List<Widget> children;
  final Widget? fab;

  @override
  Widget build(BuildContext context) {
    final gap = navGap(context);
    return Stack(
      children: [
        Positioned.fill(
          child: ListView(padding: EdgeInsets.fromLTRB(pagePad, 2, pagePad, gap + (fab == null ? 0 : 64)), children: children),
        ),
        if (fab != null) Positioned(right: pagePad, bottom: gap - 8, child: fab!),
      ],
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
  final ok = await askPasscode(context, title: 'Open locked memories');
  if (ok) store.openVault(true);
  return ok;
}

List<Widget> _byMonth(List<Item> moments, {double first = 0}) {
  final groups = <String, List<Item>>{};
  for (final m in moments) {
    groups.putIfAbsent(monthYear(m.date ?? m.createdAt), () => []).add(m);
  }
  var index = 0;
  return [
    for (final group in groups.entries)
      Section(
        title: group.key,
        top: index++ == 0 ? first : 26,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < group.value.length; i++) ...[if (i > 0) const SizedBox(height: 12), _MomentCard(item: group.value[i])],
          ],
        ),
      ),
  ];
}

int _lockedCount(Store store) => store.all(Kind.moment).where((m) => m.b('locked')).length;

class _Timeline extends StatelessWidget {
  const _Timeline();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final vault = context.feature('vault');
    final moments = store.moments();
    if (moments.isEmpty) {
      final hidden = vault && _lockedCount(store) > 0;
      return _Scroll(
        children: [
          EmptyState(
            icon: Icons.photo_camera_outlined,
            title: hidden ? 'Nothing on the timeline yet' : 'Save your first memory',
            message: hidden
                ? 'Your locked memories are under Locked. Add one here for the timeline.'
                : store.solo
                ? 'Add photos and a few words about a day you want to remember.'
                : 'Add photos and a few words about a day you want to remember. ${store.partnerFirst} sees it too.',
            action: 'Add a memory',
            onAction: () => editMoment(context),
          ),
        ],
      );
    }
    return _Scroll(
      fab: AddButton(label: 'Add a memory', onTap: () => editMoment(context)),
      children: _byMonth(moments),
    );
  }
}

class _Locked extends StatelessWidget {
  const _Locked();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final count = _lockedCount(store);

    if (!store.vaultOpen) {
      final status = !store.hasPasscode
          ? 'First you choose a 4-digit passcode.'
          : count == 0
          ? 'Nothing is locked yet.'
          : '$count locked ${count == 1 ? 'memory' : 'memories'}';
      return _Scroll(
        children: [
          Panel(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
            child: Column(
              children: [
                const IconSquare(Icons.lock_outline_rounded, size: 56),
                const SizedBox(height: 16),
                Text('Locked memories', textAlign: TextAlign.center, style: context.tt.titleMedium),
                const SizedBox(height: 6),
                Text(
                  'Memories that need your passcode to open.',
                  textAlign: TextAlign.center,
                  style: context.tt.bodyMedium?.copyWith(color: c.muted),
                ),
                const SizedBox(height: 4),
                Text(status, textAlign: TextAlign.center, style: context.tt.bodySmall),
                const SizedBox(height: 18),
                PrimaryButton(
                  label: store.hasPasscode ? 'Open with passcode' : 'Choose a passcode',
                  icon: Icons.lock_open_rounded,
                  expand: false,
                  onPressed: () => ensureVault(context),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final locked = store.all(Kind.moment).where((m) => m.b('locked')).toList()..sort((a, b) => (b.date ?? b.createdAt).compareTo(a.date ?? a.createdAt));
    void add() => _editMoment(context, locked: true);
    return _Scroll(
      fab: locked.isEmpty ? null : AddButton(label: 'Add a memory', onTap: add),
      children: [
        Panel(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Row(
            children: [
              IconSquare(Icons.lock_open_rounded, color: c.ok),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Unlocked for now', style: context.tt.titleSmall),
                    Text('They lock again when you leave the app.', style: context.tt.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SecondaryButton(label: 'Lock now', icon: Icons.lock_outline_rounded, expand: false, height: 44, onPressed: () => store.openVault(false)),
            ],
          ),
        ),
        if (locked.isEmpty)
          EmptyState(
            icon: Icons.lock_outline_rounded,
            title: 'Nothing locked yet',
            message: 'Turn on "Lock this memory" when you add or edit a memory, and it moves here.',
            action: 'Add a locked memory',
            onAction: add,
          )
        else
          ..._byMonth(locked, first: 26),
      ],
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: context.c.muted),
      const SizedBox(width: 4),
      Flexible(
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
      ),
    ],
  );
}

class _MomentCard extends StatelessWidget {
  const _MomentCard({required this.item});

  final Item item;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.read<Store>();
    final photos = item.photos;
    final date = item.date ?? item.createdAt;
    final fav = item.b('fav');
    final locked = item.b('locked');
    final place = item.s('place');
    return Semantics(
      container: true,
      button: true,
      label: 'Open memory',
      child: Panel(
        padding: EdgeInsets.zero,
        onTap: () => open(context, MomentPage(id: item.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (photos.isNotEmpty)
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
                child: AspectRatio(
                  aspectRatio: 16 / 10,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(tag: 'moment-${item.id}', child: Photo(photos.first)),
                      if (photos.length > 1)
                        Positioned(
                          right: 10,
                          top: 10,
                          child: Semantics(
                            label: '${photos.length} photos',
                            excludeSemantics: true,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(99)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.collections_outlined, size: 14, color: Colors.white),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${photos.length}',
                                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (photos.isEmpty) ...[IconSquare(locked ? Icons.lock_outline_rounded : Icons.auto_awesome_outlined, size: 44), const SizedBox(width: 14)],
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
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.tt.bodyMedium?.copyWith(color: c.muted),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 14,
                          runSpacing: 4,
                          children: [
                            _Meta(Icons.event_outlined, longDate(date)),
                            if (place.isNotEmpty) _Meta(Icons.place_outlined, place),
                            if (locked) const _Meta(Icons.lock_outline_rounded, 'Locked'),
                          ],
                        ),
                      ],
                    ),
                  ),
                  RoundButton(
                    icon: fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    tooltip: fav ? 'Remove from favourites' : 'Add to favourites',
                    size: 44,
                    plain: true,
                    color: fav ? c.accent : c.faint,
                    onTap: () => store.update(item, {'fav': !fav}),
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
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _show(int page) => _pages.animateToPage(page, duration: Motion.medium, curve: Motion.curve);

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final item = store.find(widget.id);
    if (item == null) {
      return const AppPage(
        title: 'Memory',
        children: [EmptyState(icon: Icons.photo_outlined, title: 'This memory is not here any more', message: 'It may have been deleted.')],
      );
    }
    final photos = item.photos;
    final date = item.date ?? item.createdAt;
    final fav = item.b('fav');
    final place = item.s('place');
    final page = photos.isEmpty ? 0 : _page.clamp(0, photos.length - 1);
    final name = store.nameOf(item.author);
    return AppPage(
      title: 'Memory',
      actions: [
        RoundButton(
          icon: fav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          tooltip: fav ? 'Remove from favourites' : 'Add to favourites',
          color: fav ? c.accent : null,
          onTap: () => store.update(item, {'fav': !fav}),
        ),
        RoundButton(
          icon: Icons.edit_outlined,
          tooltip: 'Edit memory',
          onTap: () => editMoment(context, item: item),
        ),
      ],
      children: [
        if (photos.isNotEmpty) ...[
          AspectRatio(
            aspectRatio: 4 / 3,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: PageView.builder(
                controller: _pages,
                itemCount: photos.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) => i == 0 ? Hero(tag: 'moment-${item.id}', child: Photo(photos[i])) : Photo(photos[i]),
              ),
            ),
          ),
          if (photos.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  RoundButton(
                    icon: Icons.chevron_left_rounded,
                    tooltip: 'Previous photo',
                    size: 44,
                    plain: true,
                    onTap: page == 0 ? null : () => _show(page - 1),
                  ),
                  const SizedBox(width: 6),
                  Semantics(
                    label: 'Photo ${page + 1} of ${photos.length}',
                    excludeSemantics: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < photos.length; i++)
                          AnimatedContainer(
                            duration: Motion.fast,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: i == page ? 18 : 7,
                            height: 7,
                            decoration: BoxDecoration(color: i == page ? c.accent : c.line, borderRadius: BorderRadius.circular(99)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  RoundButton(
                    icon: Icons.chevron_right_rounded,
                    tooltip: 'Next photo',
                    size: 44,
                    plain: true,
                    onTap: page >= photos.length - 1 ? null : () => _show(page + 1),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 18),
        ],
        Text(item.title, style: context.tt.headlineSmall),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            TagLabel('${weekday(date)}, ${longDate(date)}', color: c.muted, icon: Icons.event_outlined),
            TagLabel(inDays(daysBetween(DateTime.now(), date)), color: c.muted),
            if (place.isNotEmpty) TagLabel(place, icon: Icons.place_outlined),
            if (item.b('locked')) TagLabel('Locked', color: c.muted, icon: Icons.lock_outline_rounded),
          ],
        ),
        if (item.text.isNotEmpty) ...[const SizedBox(height: 18), Text(item.text, style: context.tt.bodyLarge?.copyWith(height: 1.6))],
        const SizedBox(height: 24),
        Row(
          children: [
            PersonAvatar(me: store.isMine(item), size: 28),
            const SizedBox(width: 10),
            Expanded(child: Text(store.solo ? 'Added by $name' : 'Added by $name. You can both see it.', style: context.tt.bodySmall)),
          ],
        ),
      ],
    );
  }
}

Future<void> editMoment(BuildContext context, {Item? item}) => _editMoment(context, item: item);

Future<void> _editMoment(BuildContext context, {Item? item, bool locked = false}) {
  final store = context.read<Store>();
  return showSheet<void>(
    context,
    title: item == null ? 'Add a memory' : 'Edit memory',
    subtitle: store.solo ? 'Only you can see this.' : 'Shared with ${store.partnerFirst}.',
    builder: (_) => _MomentForm(item: item, locked: locked),
  );
}

class _MomentForm extends StatefulWidget {
  const _MomentForm({this.item, this.locked = false});

  final Item? item;
  final bool locked;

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
  late bool _locked = widget.item?.b('locked') ?? widget.locked;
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
      toast(context, 'Give this memory a title');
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
    final store = context.read<Store>();
    final media = context.read<Media>();
    final item = widget.item;
    final places = store.sorted(Kind.place).take(8).toList();
    final vault = context.feature('vault');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InputField(controller: _title, label: 'Title', hint: 'Our first trip', autofocus: item == null),
        const SizedBox(height: 18),
        InputField(controller: _text, label: 'What happened', hint: 'A few words to remember it by', maxLines: 6, minLines: 3),
        const FieldLabel('Photos', help: 'Up to 8 photos.'),
        SizedBox(
          height: 86,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _AddTile(icon: Icons.add_photo_alternate_outlined, label: 'Add photos', busy: _picking, highlight: true, onTap: _picking ? null : _addPhotos),
              if (media.hasCamera)
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: _AddTile(icon: Icons.photo_camera_outlined, label: 'Camera', onTap: _picking ? null : () => _addPhotos(camera: true)),
                ),
              for (final id in _photos)
                Padding(
                  padding: const EdgeInsets.only(left: 10),
                  child: SizedBox(
                    width: 86,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Photo(id, radius: 14),
                        Positioned(
                          right: 0,
                          top: 0,
                          child: Tooltip(
                            message: 'Remove photo',
                            child: Semantics(
                              button: true,
                              label: 'Remove photo',
                              excludeSemantics: true,
                              child: Pressable(
                                radius: 99,
                                onTap: () => setState(() => _photos = _photos.where((p) => p != id).toList()),
                                child: SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: Center(
                                    child: Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), shape: BoxShape.circle),
                                      child: const Icon(Icons.close_rounded, size: 15, color: Colors.white),
                                    ),
                                  ),
                                ),
                              ),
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
        const SizedBox(height: 18),
        PickRow(
          icon: Icons.event_outlined,
          label: 'Date',
          value: longDate(_date),
          onTap: () async {
            final picked = await pickDate(context, initial: _date, last: DateTime.now());
            if (picked != null && mounted) setState(() => _date = picked);
          },
        ),
        const SizedBox(height: 18),
        InputField(
          controller: _place,
          label: 'Place',
          hint: 'Optional',
          help: places.isEmpty ? null : 'Type a place or pick one of yours below.',
          icon: Icons.place_outlined,
          onChanged: (_) => setState(() {}),
        ),
        if (places.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: places.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) => Pill(
                label: places[i].title,
                icon: Icons.place_outlined,
                selected: _place.text.trim() == places[i].title,
                onTap: () => setState(() => _place.text = places[i].title),
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        RowGroup(
          children: [
            ToggleRow(
              icon: Icons.favorite_border_rounded,
              title: 'Favourite',
              subtitle: 'Shows a heart on this memory',
              value: _fav,
              onChanged: (v) => setState(() => _fav = v),
            ),
            if (vault)
              ToggleRow(
                icon: Icons.lock_outline_rounded,
                title: 'Lock this memory',
                subtitle: 'It moves to Locked and needs your passcode to open',
                value: _locked,
                onChanged: (v) async {
                  if (v && !await ensureVault(context)) return;
                  if (mounted) setState(() => _locked = v);
                },
              ),
          ],
        ),
        FormActions(
          label: item == null ? 'Save memory' : 'Save changes',
          onSave: _save,
          onDelete: item == null
              ? null
              : () {
                  final nav = Navigator.of(context);
                  store.remove(item);
                  nav.pop();
                  toast(context, 'Memory deleted', action: 'Undo', onAction: () => store.restore(item));
                },
        ),
      ],
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.icon, required this.label, this.onTap, this.busy = false, this.highlight = false});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool busy;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tone = highlight ? c.accent : c.muted;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        radius: 14,
        onTap: onTap,
        child: Container(
          width: 86,
          decoration: BoxDecoration(
            color: highlight ? c.soft : c.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: highlight ? c.accent.withValues(alpha: 0.3) : c.line),
          ),
          child: busy
              ? Center(child: Loader(color: c.accent, size: 6))
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: tone),
                    const SizedBox(height: 4),
                    Text(label, style: context.tt.labelSmall?.copyWith(color: tone)),
                  ],
                ),
        ),
      ),
    );
  }
}
