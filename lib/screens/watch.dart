import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/dates.dart';
import '../core/models.dart';
import '../data/music.dart';
import '../data/store.dart';
import '../services/links.dart';
import '../ui/anim.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import 'music.dart';

String showTime(double seconds) {
  final t = seconds.isFinite && seconds > 0 ? seconds.floor() : 0;
  final h = t ~/ 3600;
  final m = (t % 3600) ~/ 60;
  final s = (t % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

double? readTime(String text) {
  final parts = text.trim().split(RegExp(r'[:.\s]+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty || parts.length > 3) return null;
  final n = parts.map(int.tryParse).toList();
  if (n.any((v) => v == null || v < 0)) return null;
  return switch (n.length) {
    1 => n[0]! * 60.0,
    2 => n[0]! * 60.0 + n[1]!,
    _ => n[0]! * 3600.0 + n[1]! * 60 + n[2]!,
  };
}

Future<void> showWatchHelp(BuildContext context) {
  final store = context.read<Store>();
  final name = store.partnerFirst;
  return showSheet<void>(
    context,
    title: 'How watching together works',
    subtitle: 'Honest about what each app allows.',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        RowGroup(
          children: [
            RowItem(
              leading: IconSquare(MusicService.youtube.icon, color: MusicService.youtube.color, solid: true, size: 36),
              title: 'YouTube: fully in step',
              subtitle: 'Plays inside Ourly on both phones. If one of you pauses, skips or jumps ahead, the other follows within a second or two. In a browser, tap the video once to start the sound.',
            ),
            RowItem(
              leading: IconSquare(MusicService.netflix.icon, color: MusicService.netflix.color, solid: true, size: 36),
              title: 'Netflix, Prime Video, Disney+ and other apps',
              subtitle: 'These apps do not let any other app play or control them. So you each open the show in its own app, and Ourly counts you in so you press play at the same moment.',
            ),
            const RowItem(
              icon: Icons.settings_remote_rounded,
              title: 'A shared remote',
              subtitle: 'Keep Ourly open on your phone while you watch. When one of you pauses here, the other phone buzzes straight away. Line up the time, then start again together.',
            ),
            RowItem(
              icon: Icons.lock_outline_rounded,
              title: 'Just the two of you',
              subtitle: 'Ourly only shares the link and the timing with $name. You each need your own account for paid apps.',
            ),
          ],
        ),
        const SizedBox(height: 18),
        PrimaryButton(label: 'Got it', onPressed: () => Navigator.of(sheet).pop()),
      ],
    ),
  );
}

Future<void> chooseShowToShare(BuildContext context) async {
  final store = context.read<Store>();
  final list = store.shows;
  if (list.isEmpty) {
    await addShow(context);
    return;
  }
  await showSheet<void>(
    context,
    title: 'Watch together',
    subtitle: 'Pick something. ${store.partnerFirst} gets a request.',
    builder: (sheet) => RowGroup(
      indent: 104,
      children: [
        for (final t in list.take(40))
          RowItem(
            leading: Poster(track: t, width: 80),
            title: t.title.isEmpty ? 'Untitled' : t.title,
            subtitle: trackService(t).known ? trackService(t).label : 'Link',
            trailing: Icon(Icons.live_tv_rounded, size: 20, color: sheet.c.accent),
            onTap: () {
              Navigator.of(sheet).pop();
              if (context.mounted) askToListen(context, t);
            },
          ),
      ],
    ),
  );
}

Future<void> addShow(BuildContext context, {Item? item}) {
  final store = context.read<Store>();
  return showSheet<void>(
    context,
    title: item == null ? 'Add something to watch' : 'Edit',
    subtitle: store.solo ? 'Only you can see this.' : 'Shared with ${store.partnerFirst}.',
    builder: (_) => _ShowForm(item: item),
  );
}

class WatchScreen extends StatelessWidget {
  const WatchScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final shows = store.shows;
    return AppPage(
      title: 'Watch together',
      actions: [RoundButton(icon: Icons.help_outline_rounded, tooltip: 'How it works', onTap: () => showWatchHelp(context))],
      bottom: PrimaryButton(label: 'Add a video or show', icon: Icons.add_rounded, onPressed: () => addShow(context)),
      children: [
        const FadeIn(child: TogetherPanel(watch: true)),
        const SizedBox(height: 16),
        const FadeIn(index: 1, child: _Platforms()),
        const SizedBox(height: 18),
        if (shows.isEmpty)
          EmptyState(
            icon: Icons.live_tv_rounded,
            title: 'Nothing to watch yet',
            message: store.solo
                ? 'Paste a link from YouTube, Netflix, Prime Video or any app.'
                : 'Paste a link from YouTube, Netflix, Prime Video or any app. ${store.partnerFirst} sees it too.',
            action: 'Add a video or show',
            onAction: () => addShow(context),
          )
        else
          LayoutBuilder(
            builder: (context, box) {
              final columns = box.maxWidth >= 600 ? 2 : 1;
              const gap = 12.0;
              final width = (box.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final (i, t) in shows.indexed)
                    SizedBox(
                      width: width,
                      child: FadeIn(
                        key: ValueKey(t.id),
                        index: i + 2,
                        child: _ShowCard(track: t),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _Platforms extends StatelessWidget {
  const _Platforms();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget chip(MusicService s, {String? label, bool live = false}) {
      final ink = c.dark ? Color.lerp(s.color, Colors.white, 0.3)! : s.deep;
      return Container(
        padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
        decoration: BoxDecoration(
          color: s.color.withValues(alpha: c.dark ? 0.2 : 0.11),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(s.icon, size: 14, color: ink),
            const SizedBox(width: 5),
            Text(label ?? s.label, style: context.tt.labelSmall?.copyWith(color: ink)),
            if (live) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(color: c.ok, borderRadius: BorderRadius.circular(99)),
                child: Text('In step', style: context.tt.labelSmall?.copyWith(color: Colors.white, fontSize: 10)),
              ),
            ],
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('WORKS WITH', style: context.tt.labelSmall?.copyWith(color: c.muted, letterSpacing: 1.1)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            chip(MusicService.youtube, live: true),
            for (final s in MusicService.watchable.skip(1)) chip(s),
            chip(MusicService.other, label: 'Any link'),
          ],
        ),
      ],
    );
  }
}

class Poster extends StatelessWidget {
  const Poster({super.key, required this.track, this.width, this.radius = 14});

  final Item track;
  final double? width;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final service = trackService(track);
    final image = track.s('image');
    final hsl = HSLColor.fromColor(service.color);
    final b = hsl.withHue((hsl.hue + 30) % 360).withLightness((hsl.lightness + 0.1).clamp(0.0, 0.7)).toColor();
    final tile = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [b, service.deep]),
      ),
      child: LayoutBuilder(
        builder: (context, box) => Center(
          child: Icon(service.icon, size: box.maxHeight * 0.38, color: Colors.white),
        ),
      ),
    );
    return SizedBox(
      width: width,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: Stack(
            fit: StackFit.expand,
            children: [
              tile,
              if (image.isNotEmpty)
                Image.network(
                  image,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShowCard extends StatelessWidget {
  const _ShowCard({required this.track});

  final Item track;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final c = context.c;
    final link = trackLink(track);
    final service = link.service;
    final live = syncsLive(track);
    final note = track.s('note');
    final title = track.title.isEmpty ? 'Untitled' : track.title;
    final active = store.activeListen?.s('track') == track.id && store.listeningLive;
    return Semantics(
      container: true,
      label: [title, service.known ? service.label : 'Link'].join(', '),
      child: Panel(
        padding: const EdgeInsets.all(10),
        onTap: () => playTrack(context, track),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                Poster(track: track),
                Positioned(
                  left: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(99)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(live ? Icons.sync_rounded : Icons.timer_outlined, size: 13, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(live ? 'Plays in step here' : 'Start together', style: context.tt.labelSmall?.copyWith(color: Colors.white)),
                      ],
                    ),
                  ),
                ),
                if (active)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(gradient: c.gradient, borderRadius: BorderRadius.circular(99)),
                      child: Text('Watching now', style: context.tt.labelSmall?.copyWith(color: Colors.white)),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 12, 6, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall?.copyWith(fontSize: 15)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ServiceTag(service: service, kind: link.kind),
                            Text(
                              store.isMine(track) ? 'Added by you' : 'Added by ${store.partnerFirst}',
                              style: context.tt.labelSmall?.copyWith(color: c.faint, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  _ShowMenu(track: track),
                ],
              ),
            ),
            if (note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
                child: Text(
                  note,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.bodySmall?.copyWith(fontStyle: FontStyle.italic, color: c.ink.withValues(alpha: 0.7)),
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (!store.solo) ...[
                  Expanded(
                    flex: 3,
                    child: PrimaryButton(label: 'Watch together', icon: Icons.live_tv_rounded, height: 44, onPressed: () => askToListen(context, track)),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  flex: 2,
                  child: SecondaryButton(
                    label: playsHere(link) ? 'Play here' : (store.solo && service.known ? 'Open ${service.label}' : 'Open'),
                    icon: playsHere(link) ? Icons.play_arrow_rounded : Icons.open_in_new_rounded,
                    height: 44,
                    onPressed: () => playTrack(context, track),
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

class _ShowMenu extends StatelessWidget {
  const _ShowMenu({required this.track});

  final Item track;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.read<Store>();
    Widget row(IconData icon, String label, [Color? color]) => Row(
      children: [
        Icon(icon, size: 20, color: color ?? c.ink.withValues(alpha: 0.8)),
        const SizedBox(width: 12),
        Text(
          label,
          style: context.tt.bodyMedium?.copyWith(color: color, fontWeight: FontWeight.w600),
        ),
      ],
    );
    return PopupMenuButton<String>(
      tooltip: 'More',
      position: PopupMenuPosition.under,
      icon: Icon(Icons.more_horiz_rounded, color: c.muted),
      onSelected: (v) {
        switch (v) {
          case 'open':
            openMusicLink(track.s('url')).then((ok) {
              if (!ok && context.mounted) toast(context, 'Could not open that link.');
            });
          case 'edit':
            addShow(context, item: track);
          case 'remove':
            store.remove(track);
            toast(context, 'Removed', action: 'Undo', onAction: () => store.restore(track));
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'open', child: row(Icons.open_in_new_rounded, trackService(track).known ? 'Open in ${trackService(track).label}' : 'Open link')),
        PopupMenuItem(value: 'edit', child: row(Icons.edit_outlined, 'Edit')),
        PopupMenuItem(value: 'remove', child: row(Icons.delete_outline_rounded, 'Remove', c.bad)),
      ],
    );
  }
}

class _ShowForm extends StatefulWidget {
  const _ShowForm({this.item});

  final Item? item;

  @override
  State<_ShowForm> createState() => _ShowFormState();
}

class _ShowFormState extends State<_ShowForm> {
  late final _url = TextEditingController(text: widget.item?.s('url') ?? '');
  late final _title = TextEditingController(text: widget.item?.title ?? '');
  late final _note = TextEditingController(text: widget.item?.s('note') ?? '');
  MusicLink _link = MusicLink.none;
  String _image = '';
  bool _loading = false;
  bool _titleTouched = false;
  Timer? _debounce;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    if (item != null) {
      _titleTouched = true;
      _image = item.s('image');
      _link = parseLink(item.s('url'));
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _url.dispose();
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _parse(String text) {
    final link = parseLink(text);
    if (link.url == _link.url) {
      setState(() {});
      return;
    }
    _debounce?.cancel();
    _request++;
    setState(() {
      _link = link;
      _loading = false;
      _image = link.wideThumbnail;
      if (!_titleTouched) _title.text = link.title;
    });
    if (!link.valid || !link.service.fetches) return;
    setState(() => _loading = true);
    _debounce = Timer(const Duration(milliseconds: 350), () => _fetch(link));
  }

  Future<void> _fetch(MusicLink link) async {
    final id = ++_request;
    final info = await fetchInfo(link);
    if (!mounted || id != _request) return;
    setState(() {
      _loading = false;
      if (info == null) return;
      if (!_titleTouched && info.title.isNotEmpty) _title.text = info.title;
      if (info.image.isNotEmpty && link.wideThumbnail.isEmpty) _image = info.image;
    });
  }

  Future<void> _paste() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      if (!mounted) return;
      if (text.isEmpty) {
        toast(context, 'Nothing to paste. Copy a link first.');
        return;
      }
      _url.text = text;
      _parse(text);
    } catch (_) {
      if (mounted) toast(context, 'Could not read the clipboard. Long-press the box to paste.');
    }
  }

  void _save() {
    if (!_link.valid) {
      toast(context, 'Paste a link to the video or show.');
      return;
    }
    final title = _title.text.trim();
    if (title.isEmpty) {
      toast(context, 'Add a title so you both know what it is.');
      return;
    }
    final store = context.read<Store>();
    final item = widget.item;
    if (item == null) {
      store.addTrack(_link, title: title, image: _image, note: _note.text.trim(), watch: true);
    } else {
      store.update(item, {
        'url': _link.url,
        'service': _link.service.id,
        'kind': _link.kind,
        'title': title,
        'image': _image,
        'videoId': _link.videoId,
        'listId': _link.listId,
        'note': _note.text.trim(),
      });
    }
    Haptic.success();
    Navigator.of(context).pop();
    toast(context, item != null || store.solo ? 'Saved' : 'Saved. ${store.partnerFirst} can see it too.');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final link = _link;
    final service = link.service;
    final typed = _url.text.trim().isNotEmpty;
    final Widget detect;
    if (!typed) {
      detect = Text(
        'YouTube plays in step inside Ourly. Netflix, Prime Video, Disney+ and other apps start together with a countdown.',
        key: const ValueKey('hint'),
        style: context.tt.bodySmall,
      );
    } else if (!link.valid) {
      detect = Row(
        key: const ValueKey('bad'),
        children: [
          Icon(Icons.link_off_rounded, size: 20, color: c.warn),
          const SizedBox(width: 10),
          Expanded(
            child: Text('That does not look like a link yet.', style: context.tt.bodyMedium?.copyWith(color: c.muted)),
          ),
        ],
      );
    } else {
      final live = link.playsInOurly;
      detect = Row(
        key: ValueKey('ok-${service.id}'),
        children: [
          IconSquare(service.icon, color: service.color, solid: true, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(service.known ? service.label : 'A link', style: context.tt.titleSmall),
                Text(
                  live
                      ? 'Plays in step inside Ourly'
                      : (service.known ? 'You each open it in ${service.label} and start together' : 'Opens in the browser. You start together'),
                  style: context.tt.bodySmall,
                ),
              ],
            ),
          ),
          Icon(Icons.check_circle_rounded, color: c.ok, size: 22),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InputField(
          controller: _url,
          label: 'Link',
          hint: 'Paste a YouTube, Netflix or any video link',
          icon: Icons.link_rounded,
          keyboard: TextInputType.url,
          capitalization: TextCapitalization.none,
          autofocus: widget.item == null,
          onChanged: _parse,
          suffix: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: QuietButton(label: 'Paste', icon: Icons.content_paste_rounded, onPressed: _paste),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: Motion.off(context) ? Duration.zero : Motion.medium,
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
          child: detect,
        ),
        if (link.valid) ...[
          const SizedBox(height: 14),
          _loading
              ? const AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Skeleton(height: double.infinity, radius: 14),
                )
              : _PreviewPoster(service: service, image: _image),
        ],
        const SizedBox(height: 18),
        InputField(
          controller: _title,
          label: 'Title',
          hint: 'Film, show or video name',
          icon: Icons.movie_outlined,
          capitalization: TextCapitalization.words,
          onChanged: (_) => setState(() => _titleTouched = true),
        ),
        const SizedBox(height: 14),
        InputField(controller: _note, label: 'Episode or note', hint: 'Optional. Season 2, episode 4', icon: Icons.notes_rounded, maxLines: 3, minLines: 1),
        FormActions(
          label: widget.item == null ? 'Save' : 'Save changes',
          onSave: _save,
          onDelete: widget.item == null
              ? null
              : () {
                  final store = context.read<Store>();
                  final item = widget.item!;
                  store.remove(item);
                  Navigator.of(context).pop();
                  toast(context, 'Removed', action: 'Undo', onAction: () => store.restore(item));
                },
        ),
      ],
    );
  }
}

class _PreviewPoster extends StatelessWidget {
  const _PreviewPoster({required this.service, required this.image});

  final MusicService service;
  final String image;

  @override
  Widget build(BuildContext context) {
    final probe = Item(
      id: '',
      kind: Kind.track,
      data: {'service': service.id, 'image': image},
      author: '',
      createdAt: DateTime(2000),
      updatedAt: DateTime(2000),
    );
    return Poster(track: probe);
  }
}

class WatchRemote extends StatefulWidget {
  const WatchRemote({super.key, required this.listenId, required this.trackId});

  final String listenId;
  final String trackId;

  @override
  State<WatchRemote> createState() => _WatchRemoteState();
}

class _WatchRemoteState extends State<WatchRemote> {
  String _seen = '';

  void _notice(Store store, Item l, String key) {
    if (_seen == key) return;
    final first = _seen.isEmpty;
    _seen = key;
    final actor = l.s('actor');
    if (first || actor.isEmpty || actor == store.me) return;
    final name = store.partnerFirst;
    final status = l.s('status');
    final at = showTime(l.n('position') ?? 0);
    final message = switch (status) {
      MusicKeys.paused when l.data['ready'] != true => '$name paused at $at. Pause yours too.',
      MusicKeys.playing when (l.t('startAt')?.isAfter(DateTime.now()) ?? false) => '$name started the countdown. Get ready to press play.',
      MusicKeys.playing => '$name lined up to $at.',
      _ => '',
    };
    if (message.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Haptic.heavy();
      toast(context, message);
    });
  }

  Future<void> _lineUp(Item l, double now) async {
    final store = context.read<Store>();
    final seconds = await showSheet<double>(
      context,
      title: 'Line up the time',
      subtitle: 'Type where you are in the show. ${store.partnerFirst} sees it straight away.',
      builder: (_) => _TimeForm(initial: now),
    );
    if (seconds == null || !mounted) return;
    final fresh = store.find(l.id);
    if (fresh == null) return;
    store.seekListen(seconds, fresh);
    Haptic.success();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final l = store.find(widget.listenId);
    final track = store.find(widget.trackId);
    if (l == null || track == null) return const SizedBox.shrink();
    final name = store.partnerFirst;
    final link = trackLink(track);
    final service = link.service;
    final app = service.known ? service.label : 'the browser';
    final status = l.s('status');
    final ready = l.data['ready'] == true;
    final now = DateTime.now();
    final start = l.t('startAt');
    final position = store.listenPosition(l, now);
    final meReady = store.isReady(l, store.me);
    final themReady = l.strings('readyBy').any((id) => id != store.me);
    _notice(store, l, '$status|${l.s('startAt')}|${l.n('position')}');

    Widget step(int n, String text, [Widget? action]) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(gradient: c.gradient, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(
              '$n',
              style: context.tt.labelSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(text, style: context.tt.bodyMedium?.copyWith(height: 1.35)),
                ),
                if (action != null) Padding(padding: const EdgeInsets.only(top: 8), child: action),
              ],
            ),
          ),
        ],
      ),
    );

    Widget readyRow() => Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(
        color: c.dark ? Colors.white.withValues(alpha: 0.06) : Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.edge),
      ),
      child: Row(
        children: [
          _Who(me: true, ready: meReady),
          const SizedBox(width: 6),
          _Who(me: false, ready: themReady),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              themReady ? (meReady ? 'You are both ready' : '$name is ready') : 'Waiting for $name',
              style: context.tt.bodySmall?.copyWith(fontWeight: FontWeight.w600, color: c.ink),
            ),
          ),
          Pill(
            label: meReady ? 'Ready' : 'I am ready',
            icon: meReady ? Icons.check_rounded : null,
            selected: meReady,
            onTap: () {
              Haptic.light();
              store.markReady(l, !meReady);
            },
          ),
        ],
      ),
    );

    final openButton = SecondaryButton(
      label: service.known ? 'Open ${service.label}' : 'Open link',
      icon: Icons.open_in_new_rounded,
      height: 44,
      expand: false,
      onPressed: () => openMusicLink(link.url),
    );

    final List<Widget> body;
    if (status == MusicKeys.paused) {
      final actor = l.s('actor');
      body = [
        if (ready) ...[
          Text('Get ready', style: context.tt.titleLarge),
          const SizedBox(height: 4),
          Text('You each watch in $app. Ourly counts you in.', style: context.tt.bodySmall),
          const SizedBox(height: 16),
          step(1, 'Open it in $app on your phone, TV or laptop.', openButton),
          step(
            2,
            position < 1 ? 'Pause it right at the start.' : 'Pause it at ${showTime(position)}.',
            QuietButton(label: 'Start from another time', icon: Icons.schedule_rounded, onPressed: () => _lineUp(l, position)),
          ),
          step(3, 'When you are both ready, tap Start together. When it reaches zero, you both press play.'),
        ] else ...[
          Text('Paused at ${showTime(position)}', style: Fonts.display(size: 40, color: c.ink)),
          const SizedBox(height: 6),
          Text(
            actor == store.me ? 'You paused for you both. $name was told.' : '$name paused. Pause yours at the same spot.',
            style: context.tt.bodyMedium?.copyWith(color: c.muted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              QuietButton(label: 'Line up the time', icon: Icons.schedule_rounded, onPressed: () => _lineUp(l, position)),
              QuietButton(
                label: service.known ? 'Open ${service.label}' : 'Open link',
                icon: Icons.open_in_new_rounded,
                onPressed: () => openMusicLink(link.url),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        readyRow(),
        const SizedBox(height: 14),
        PrimaryButton(
          label: ready ? 'Start together' : 'Start again together',
          icon: Icons.play_arrow_rounded,
          onPressed: () {
            Haptic.success();
            store.resumeListen(position, l, const Duration(seconds: 5));
          },
        ),
        if (!themReady)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Best to wait until $name is ready too.', textAlign: TextAlign.center, style: context.tt.bodySmall),
          ),
      ];
    } else {
      final fresh = start != null && now.difference(start) < const Duration(seconds: 4);
      body = [
        AnimatedSwitcher(
          duration: Motion.off(context) ? Duration.zero : Motion.medium,
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
          child: fresh
              ? Container(
                  key: const ValueKey('go'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(gradient: c.gradient, borderRadius: BorderRadius.circular(18)),
                  child: Pulse(
                    child: Text(
                      'Press play now',
                      textAlign: TextAlign.center,
                      style: context.tt.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                )
              : Text(
                  'IN STEP',
                  key: const ValueKey('step'),
                  style: context.tt.labelSmall?.copyWith(color: c.ok, letterSpacing: 1.2),
                ),
        ),
        const SizedBox(height: 10),
        Text(showTime(position), style: Fonts.display(size: 64, color: c.ink)),
        Text(
          start == null ? 'Where you should both be now.' : 'Where you should both be now. Started together at ${clock(start.toLocal())}.',
          style: context.tt.bodySmall,
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Pause for us both',
          icon: Icons.pause_rounded,
          onPressed: () {
            Haptic.success();
            store.pauseListen(position, l);
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: SecondaryButton(label: 'Line up', icon: Icons.schedule_rounded, height: 46, onPressed: () => _lineUp(l, position)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SecondaryButton(
                label: service.known ? service.label : 'Open link',
                icon: Icons.open_in_new_rounded,
                height: 46,
                onPressed: () => openMusicLink(link.url),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text('If one of you drifts, pause for you both, line up, then start again.', style: context.tt.bodySmall),
      ];
    }

    return Panel(
      color: c.tintOf(service.color),
      borderColor: service.color.withValues(alpha: 0.25),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
    );
  }
}

class _Who extends StatelessWidget {
  const _Who({required this.me, required this.ready});

  final bool me;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        PersonAvatar(me: me, size: 34),
        Positioned(
          right: -3,
          bottom: -3,
          child: AnimatedContainer(
            duration: Motion.fast,
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: ready ? c.ok : c.faint,
              shape: BoxShape.circle,
              border: Border.all(color: c.dark ? c.surface : Colors.white, width: 2),
            ),
            child: Icon(ready ? Icons.check_rounded : Icons.more_horiz_rounded, size: 9, color: Colors.white),
          ),
        ),
      ],
    );
  }
}

class _TimeForm extends StatefulWidget {
  const _TimeForm({required this.initial});

  final double initial;

  @override
  State<_TimeForm> createState() => _TimeFormState();
}

class _TimeFormState extends State<_TimeForm> {
  late final _time = TextEditingController(text: showTime(widget.initial));

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  void _done() {
    final seconds = readTime(_time.text);
    if (seconds == null) {
      toast(context, 'Type the time like 42:10 or 1:05:30.');
      return;
    }
    Navigator.of(context).pop(seconds);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InputField(
          controller: _time,
          label: 'Time in the show',
          hint: '42:10',
          icon: Icons.schedule_rounded,
          keyboard: TextInputType.datetime,
          autofocus: true,
          onSubmitted: (_) => _done(),
        ),
        const SizedBox(height: 8),
        Text('Minutes and seconds, like 42:10. Add hours for films, like 1:05:30.', style: context.tt.bodySmall),
        const SizedBox(height: 18),
        PrimaryButton(label: 'Line up here', onPressed: _done),
      ],
    );
  }
}

class WatchCard extends StatelessWidget {
  const WatchCard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    const tone = Bold.ink;
    final fg = onTone(c, tone);
    final shows = store.shows;
    final count = shows.length;
    final l = store.solo ? null : store.activeListen;
    final active = watching(store.trackOf(l));
    final pending = active && store.pendingRequestForMe != null;
    final live = active && store.listeningLive;
    final subtitle = count == 0 ? 'YouTube in step, Netflix and more with a countdown' : (count == 1 ? '1 thing to watch' : '$count things to watch');
    return Semantics(
      button: true,
      label: ['Watch together', subtitle, if (pending) '${store.partnerFirst} wants to watch with you'].join(', '),
      excludeSemantics: true,
      child: Pressable(
        radius: 26,
        onTap: () => open(context, const WatchScreen()),
        child: Container(
          constraints: const BoxConstraints(minHeight: 132),
          decoration: BoxDecoration(
            gradient: boldGradient(c, tone),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [BoxShadow(color: bold(c, tone).withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 10), spreadRadius: -6)],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: CustomPaint(
              painter: Doodle(seed: 23, color: fg.withValues(alpha: 0.09)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 14, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(gradient: c.gradient, shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: pending ? Pulse(child: Icon(Icons.live_tv_rounded, size: 19, color: fg)) : Icon(Icons.live_tv_rounded, size: 19, color: fg),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Watch together',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.tt.titleMedium?.copyWith(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.3, color: fg),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            pending ? '${store.partnerFirst} wants to watch with you' : (live ? 'Watching now' : subtitle),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.tt.bodySmall?.copyWith(color: fg.withValues(alpha: 0.78)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _Screens(shows: shows.take(2).toList(), ring: fg),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Screens extends StatelessWidget {
  const _Screens({required this.shows, required this.ring});

  final List<Item> shows;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    Widget frame(Widget child, double angle) => Transform.rotate(
      angle: angle,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ring.withValues(alpha: 0.85), width: 2),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 12, offset: const Offset(0, 6))],
        ),
        child: child,
      ),
    );
    final first = shows.isNotEmpty ? Poster(track: shows[0], width: 104, radius: 12) : _blank(MusicService.netflix);
    final second = shows.length > 1 ? Poster(track: shows[1], width: 104, radius: 12) : _blank(MusicService.youtube);
    return ExcludeSemantics(
      child: SizedBox(
        width: 132,
        height: 96,
        child: Looping(
          duration: const Duration(seconds: 6),
          builder: (context, t, _) => Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(left: 0, top: 4 + math.sin(t * math.pi * 2) * 2, child: frame(second, -0.1)),
              Positioned(left: 24, top: 34 + math.sin((t + 0.4) * math.pi * 2) * 2, child: frame(first, 0.08)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _blank(MusicService service) => SizedBox(
    width: 104,
    child: AspectRatio(
      aspectRatio: 16 / 9,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: DecoratedBox(
          decoration: BoxDecoration(color: service.deep),
          child: Center(child: Icon(service.icon, color: Colors.white, size: 26)),
        ),
      ),
    ),
  );
}
