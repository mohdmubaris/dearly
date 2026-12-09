import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart' as yt;

import '../core/dates.dart';
import '../core/models.dart';
import '../data/music.dart';
import '../data/store.dart';
import '../services/links.dart';
import '../services/tube_none.dart' if (dart.library.js_interop) '../services/tube_web.dart';
import '../ui/anim.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import 'playlists.dart';
import 'watch.dart';

class _Auto {
  static final _seen = <String>{};
  static final launched = <String>{};
  static int sessionPages = 0;
  static VoidCallback? soloClose;

  static void check(BuildContext context, Store store) {
    if (store.solo || !store.signedIn) return;
    final l = store.activeListen;
    if (l == null) return;
    if (l.s('status') == MusicKeys.paused && l.data['ready'] == true) {
      if (DateTime.now().difference(l.updatedAt) > const Duration(minutes: 2)) return;
      if (!_seen.add('${l.id}@ready') || sessionPages > 0) return;
      _open(context, l.id);
      return;
    }
    if (l.s('status') != MusicKeys.playing) return;
    final at = l.t('startAt');
    if (at == null) return;
    if (!_seen.add('${l.id}@${l.s('startAt')}')) return;
    final left = at.difference(DateTime.now());
    if (left < const Duration(milliseconds: 900) || left > const Duration(seconds: 30)) return;
    if (sessionPages > 0) return;
    _open(context, l.id);
  }

  static void _open(BuildContext context, String id) {
    final nav = Navigator.maybeOf(context, rootNavigator: true);
    if (nav == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (sessionPages > 0 || !nav.mounted) return;
      soloClose?.call();
      nav.push(MaterialPageRoute<void>(builder: (_) => _PlayerPage(listenId: id)));
    });
  }
}

String _doing(Item? track) => watching(track) ? 'Watching' : 'Listening';

IconData _togetherIcon(Item? track) => watching(track) ? Icons.live_tv_rounded : Icons.headphones_rounded;

int _seedOf(String text) {
  var h = 7;
  for (final unit in text.codeUnits) {
    h = (h * 31 + unit) & 0x7fffffff;
  }
  return h;
}

String _time(double seconds) {
  final t = seconds.isFinite && seconds > 0 ? seconds.floor() : 0;
  final h = t ~/ 3600;
  final m = (t % 3600) ~/ 60;
  final s = (t % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

Color _tagInk(Palette c, MusicService service) => c.dark ? Color.lerp(service.color, Colors.white, 0.3)! : service.deep;

String _partnerOf(Store store) => store.partnerFirst;

Future<void> playTrack(BuildContext context, Item track) async {
  final link = trackLink(track);
  if (playsHere(link)) {
    await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => _PlayerPage(trackId: track.id)));
    return;
  }
  final ok = await openMusicLink(link.url);
  if (!context.mounted) return;
  if (!ok) toast(context, 'Could not open that link.');
}

Future<void> openListenPlayer(BuildContext context) async {
  final store = context.read<Store>();
  final l = store.activeListen;
  if (l == null || _Auto.sessionPages > 0) return;
  await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(builder: (_) => _PlayerPage(listenId: l.id)));
}

void askToListen(BuildContext context, Item track) {
  final store = context.read<Store>();
  if (store.solo || (!trackService(track).known && !watching(track))) return;
  final name = _partnerOf(store);
  store.requestListen(track);
  Haptic.success();
  toast(context, store.paired || store.isDemo ? 'Sent. Waiting for $name to answer.' : '$name will see this once you two are connected.');
}

void endListening(BuildContext context, [Item? listen]) {
  final store = context.read<Store>();
  final track = store.trackOf(listen ?? store.activeListen);
  store.endListen(listen);
  toast(context, 'Stopped ${_doing(track).toLowerCase()} together');
}

Future<void> showListenHelp(BuildContext context) {
  final store = context.read<Store>();
  final name = _partnerOf(store);
  return showSheet<void>(
    context,
    title: 'How listening together works',
    subtitle: 'Honest about what each app can do.',
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        RowGroup(
          children: [
            RowItem(
              leading: IconSquare(MusicService.youtube.icon, color: MusicService.youtube.color, solid: true, size: 36),
              title: 'YouTube and YouTube Music',
              subtitle: 'Play inside Ourly on both phones. If one of you pauses or skips, the other phone follows within a second or two. In a browser, tap the video once to start the sound.',
            ),
            RowItem(
              leading: IconSquare(MusicService.spotify.icon, color: MusicService.spotify.color, solid: true, size: 36),
              title: 'Spotify, Apple Music and other apps',
              subtitle: 'Open in their own apps at the same moment. Each phone plays its own copy, so you each need the app and your own account. Pausing on one phone will not pause the other.',
            ),
            const RowItem(
              icon: Icons.timer_outlined,
              title: 'The same moment',
              subtitle: 'Both phones count down together using their own clocks, so you may be a beat apart.',
            ),
            RowItem(
              icon: Icons.lock_outline_rounded,
              title: 'Just the two of you',
              subtitle: 'Ourly only shares the link and when to start with $name. It never sees your music accounts.',
            ),
          ],
        ),
        const SizedBox(height: 18),
        PrimaryButton(label: 'Got it', onPressed: () => Navigator.of(sheet).pop()),
      ],
    ),
  );
}

Future<void> chooseSongToShare(BuildContext context) async {
  final store = context.read<Store>();
  final current = store.currentFavourites;
  final list = [
    ...current,
    for (final t in store.tracks)
      if (!current.contains(t)) t,
  ].where((t) => trackService(t).known && t.s('kind') != 'search').toList();
  if (list.isEmpty) {
    await addMusic(context);
    return;
  }
  await showSheet<void>(
    context,
    title: 'Listen together',
    subtitle: 'Pick a song. ${_partnerOf(store)} gets a request.',
    builder: (sheet) => RowGroup(
      indent: 72,
      children: [
        for (final t in list.take(40))
          RowItem(
            leading: TrackCover.of(t, size: 44, radius: 12),
            title: t.title.isEmpty ? 'Untitled' : t.title,
            subtitle: [if (t.s('artist').isNotEmpty) t.s('artist'), trackService(t).label].join(' · '),
            trailing: Icon(Icons.headphones_rounded, size: 20, color: sheet.c.accent),
            onTap: () {
              Navigator.of(sheet).pop();
              if (context.mounted) askToListen(context, t);
            },
          ),
      ],
    ),
  );
}

Future<void> addMusic(BuildContext context, {Item? item, String? url, String? playlist}) {
  final store = context.read<Store>();
  return showSheet<void>(
    context,
    title: item == null ? 'Add music' : 'Edit',
    subtitle: store.solo ? 'Only you can see this.' : 'Shared with ${_partnerOf(store)}.',
    builder: (_) => _AddForm(
      item: item,
      url: url,
      playlist: playlist,
      onImport: (text) {
        if (context.mounted) importSongs(context, text: text, playlist: playlist);
      },
    ),
  );
}

class MusicScreen extends StatefulWidget {
  const MusicScreen({super.key});

  @override
  State<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends State<MusicScreen> {
  late String _list = context.read<Store>().currentFavourites.isEmpty ? 'all' : MusicKeys.current;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    _Auto.check(context, store);
    final c = context.c;
    final lists = _list == 'playlists';
    final shown = lists ? const <Item>[] : store.tracksIn(_list);
    final everything = store.tracks;
    final playlists = store.playlists;
    final empty = everything.isEmpty && playlists.isEmpty;
    final caption = switch (_list) {
      MusicKeys.current => store.solo ? 'What you have on repeat right now' : 'What you two have on repeat right now',
      MusicKeys.alltime => 'The songs that will always be yours',
      'playlists' => store.solo ? 'Playlists you made here and saved from your apps' : 'Playlists you two made here and saved from your apps',
      _ => store.solo ? 'Everything you have saved' : 'Everything either of you has saved',
    };
    final total = lists ? playlists.length + store.savedPlaylists.length : shown.length;
    return AppPage(
      title: 'Music together',
      actions: [RoundButton(icon: Icons.help_outline_rounded, tooltip: 'How it works', onTap: () => showListenHelp(context))],
      bottom: Row(
        children: [
          Expanded(
            child: SecondaryButton(label: 'Import', icon: Icons.playlist_add_rounded, onPressed: () => importSongs(context)),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: PrimaryButton(label: 'Add music', icon: Icons.add_rounded, onPressed: () => addMusic(context)),
          ),
        ],
      ),
      children: [
        const FadeIn(child: TogetherPanel()),
        const SizedBox(height: 20),
        if (!empty) ...[
          Segments<String>(
            items: const [(MusicKeys.current, 'Current'), (MusicKeys.alltime, 'All-time'), ('playlists', 'Playlists'), ('all', 'All')],
            value: _list,
            onChanged: (v) => setState(() => _list = v),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 12),
            child: Row(
              children: [
                Expanded(child: Text(caption, style: context.tt.bodySmall)),
                Text(
                  lists ? (total == 1 ? '1 playlist' : '$total playlists') : (total == 1 ? '1 saved' : '$total saved'),
                  style: context.tt.labelMedium?.copyWith(color: c.muted),
                ),
              ],
            ),
          ),
        ],
        AnimatedSwitcher(
          duration: Motion.off(context) ? Duration.zero : Motion.medium,
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
          child: KeyedSubtree(
            key: ValueKey('$_list-${shown.isEmpty}-$empty'),
            child: empty
                ? EmptyState(
                    icon: Icons.library_music_outlined,
                    title: store.solo ? 'Start your soundtrack' : 'Start your shared soundtrack',
                    message: store.solo
                        ? 'Paste a link from any music app, or import a whole playlist.'
                        : 'Paste a link from any music app, or import a whole playlist. ${_partnerOf(store)} sees it too.',
                    action: 'Add music',
                    onAction: () => addMusic(context),
                  )
                : lists
                ? const PlaylistsView()
                : shown.isEmpty
                ? EmptyState(
                    icon: Icons.favorite_border_rounded,
                    title: _list == MusicKeys.current ? 'Nothing on repeat yet' : 'No all-time favourites yet',
                    message: _list == MusicKeys.current ? 'Tap Current on a song to keep it here.' : 'Tap All-time on a song that will always be yours.',
                  )
                : TrackList(tracks: shown),
          ),
        ),
      ],
    );
  }
}

class TrackList extends StatelessWidget {
  const TrackList({super.key, required this.tracks, this.playlist});

  final List<Item> tracks;
  final String? playlist;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final columns = box.maxWidth >= 600 ? 2 : 1;
      if (columns == 1) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, t) in tracks.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FadeIn(
                  key: ValueKey(t.id),
                  index: i,
                  child: TrackCard(track: t, playlist: playlist),
                ),
              ),
          ],
        );
      }
      return Column(
        children: [
          for (var i = 0; i < tracks.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: FadeIn(
                      key: ValueKey(tracks[i].id),
                      index: i,
                      child: TrackCard(track: tracks[i], playlist: playlist),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: i + 1 < tracks.length
                        ? FadeIn(
                            key: ValueKey(tracks[i + 1].id),
                            index: i + 1,
                            child: TrackCard(track: tracks[i + 1], playlist: playlist),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class TrackCard extends StatelessWidget {
  const TrackCard({super.key, required this.track, this.playlist});

  final Item track;
  final String? playlist;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final c = context.c;
    final link = trackLink(track);
    final service = link.service;
    final live = store.listeningLive && store.activeListen?.s('track') == track.id;
    final artist = track.s('artist');
    final note = track.s('note');
    final here = playsHere(link);
    final title = track.title.isEmpty ? 'Untitled' : track.title;
    return Semantics(
      container: true,
      label: [title, if (artist.isNotEmpty) artist, service.label].join(', '),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(12, 12, 6, 6),
        onTap: () => playTrack(context, track),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                TrackCover.of(track, size: 68, radius: 18),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall?.copyWith(fontSize: 15)),
                      if (artist.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Text(artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
                        ),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ServiceTag(service: service, kind: link.kind),
                          Text(
                            store.isMine(track) ? 'Added by you' : 'Added by ${_partnerOf(store)}',
                            style: context.tt.labelSmall?.copyWith(color: c.faint, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _PlayButton(
                    live: live,
                    here: here,
                    tooltip: here ? 'Play $title' : 'Open in ${service.known ? service.label : 'browser'}',
                    onTap: () => playTrack(context, track),
                  ),
                ),
              ],
            ),
            if (note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 10, 8, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.format_quote_rounded, size: 16, color: c.faint),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        note,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.tt.bodySmall?.copyWith(fontStyle: FontStyle.italic, color: c.ink.withValues(alpha: 0.7)),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                _Heart(label: 'Current', on: store.inList(track, MusicKeys.current), onTap: () => store.toggleList(track, MusicKeys.current)),
                const SizedBox(width: 8),
                _Heart(label: 'All-time', on: store.inList(track, MusicKeys.alltime), onTap: () => store.toggleList(track, MusicKeys.alltime)),
                const Spacer(),
                _MoreMenu(track: track, playlist: playlist),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreMenu extends StatelessWidget {
  const _MoreMenu({required this.track, this.playlist});

  final Item track;
  final String? playlist;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.read<Store>();
    final service = trackService(track);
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
          case 'together':
            askToListen(context, track);
          case 'list':
            chooseList(context, track);
          case 'unlist':
            final list = playlist!;
            store.removeFromList(track, list);
            toast(context, 'Removed from ${store.listName(list)}', action: 'Undo', onAction: () => store.addToList(track, list));
          case 'edit':
            addMusic(context, item: track);
          case 'remove':
            store.remove(track);
            toast(context, 'Removed', action: 'Undo', onAction: () => store.restore(track));
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'open', child: row(Icons.open_in_new_rounded, service.known ? 'Open in ${service.label}' : 'Open link')),
        if (!store.solo && service.known && track.s('kind') != 'search')
          PopupMenuItem(value: 'together', child: row(Icons.headphones_rounded, 'Listen together')),
        PopupMenuItem(value: 'list', child: row(Icons.playlist_add_rounded, 'Add to a playlist')),
        if (playlist != null) PopupMenuItem(value: 'unlist', child: row(Icons.playlist_remove_rounded, 'Remove from ${store.listName(playlist!)}')),
        PopupMenuItem(value: 'edit', child: row(Icons.edit_outlined, 'Edit')),
        PopupMenuItem(value: 'remove', child: row(Icons.delete_outline_rounded, 'Delete song', c.bad)),
      ],
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.live, required this.here, required this.tooltip, required this.onTap});

  final bool live;
  final bool here;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: Pressable(
          radius: 99,
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: c.gradient,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: c.accent.withValues(alpha: 0.3), blurRadius: 14, offset: const Offset(0, 5))],
            ),
            alignment: Alignment.center,
            child: live
                ? const _Equaliser(color: Colors.white, height: 16, width: 3)
                : Icon(here ? Icons.play_arrow_rounded : Icons.open_in_new_rounded, color: Colors.white, size: here ? 26 : 19),
          ),
        ),
      ),
    );
  }
}

class _Heart extends StatelessWidget {
  const _Heart({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tone = c.accent;
    final calm = Motion.off(context);
    return Semantics(
      button: true,
      toggled: on,
      label: '$label favourite',
      excludeSemantics: true,
      child: Builder(
        builder: (spot) => Pressable(
          radius: 99,
          haptic: false,
          onTap: () {
            if (on) {
              Haptic.light();
            } else {
              Haptic.success();
              Celebrate.hearts(spot, origin: Celebrate.centerOf(spot), count: 8);
            }
            onTap();
          },
          child: AnimatedContainer(
            duration: Motion.fast,
            height: 34,
            padding: const EdgeInsets.fromLTRB(10, 0, 12, 0),
            decoration: BoxDecoration(
              color: on ? c.tintOf(tone) : (c.dark ? Colors.white.withValues(alpha: 0.05) : Colors.white.withValues(alpha: 0.6)),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: on ? tone.withValues(alpha: 0.35) : c.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  key: ValueKey(on),
                  tween: Tween(begin: on && !calm ? 0.3 : 1, end: 1),
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.elasticOut,
                  builder: (_, s, child) => Transform.scale(scale: s, child: child),
                  child: Icon(on ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 17, color: on ? tone : c.muted),
                ),
                const SizedBox(width: 6),
                Text(label, style: context.tt.labelMedium?.copyWith(color: on ? tone : c.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ServiceTag extends StatelessWidget {
  const ServiceTag({super.key, required this.service, required this.kind});

  final MusicService service;
  final String kind;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ink = _tagInk(c, service);
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 3, 8, 3),
      decoration: BoxDecoration(
        color: service.color.withValues(alpha: c.dark ? 0.2 : 0.11),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(service.icon, size: 13, color: ink),
          const SizedBox(width: 4),
          Text(service.known ? '${service.label} · ${musicKindLabel(kind)}' : 'Link', style: context.tt.labelSmall?.copyWith(color: ink)),
        ],
      ),
    );
  }
}

class TrackCover extends StatelessWidget {
  const TrackCover({super.key, required this.service, required this.image, required this.seed, this.size = 64, this.radius = 16});

  static TrackCover of(Item track, {double size = 64, double radius = 16}) =>
      TrackCover(service: trackService(track), image: track.s('image'), seed: _seedOf('${track.title}${track.s('artist')}'), size: size, radius: radius);

  final MusicService service;
  final String image;
  final int seed;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final tile = _Tile(service: service, seed: seed, size: size, radius: radius);
    if (image.isEmpty) return tile;
    final letterbox = image.contains('hqdefault') || image.contains('sddefault') || image.contains('/0.jpg');
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            tile,
            Transform.scale(
              scale: letterbox ? 1.34 : 1,
              child: Image.network(
                image,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
                frameBuilder: (context, child, frame, sync) =>
                    sync ? child : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: Motion.medium, child: child),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.service, required this.seed, required this.size, required this.radius});

  final MusicService service;
  final int seed;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final hsl = HSLColor.fromColor(service.color);
    final turn = (seed % 50) - 25.0;
    final a = hsl.withHue((hsl.hue + turn + 360) % 360).toColor();
    final b = hsl.withHue((hsl.hue + turn + 34 + 360) % 360).withLightness((hsl.lightness + 0.12).clamp(0.0, 0.78)).toColor();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [b, a]),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: CustomPaint(
          painter: _Rings(Colors.white.withValues(alpha: 0.16)),
          child: Center(
            child: Icon(service.icon, size: size * 0.42, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _Rings extends CustomPainter {
  _Rings(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.88, size.height * 0.9);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, size.width / 60);
    for (final r in [0.22, 0.4, 0.58, 0.76]) {
      canvas.drawCircle(center, size.width * r, pen);
    }
  }

  @override
  bool shouldRepaint(_Rings old) => old.color != color;
}

class _Equaliser extends StatelessWidget {
  const _Equaliser({this.color, this.height = 18, this.width = 3.5, this.playing = true});

  final Color? color;
  final double height;
  final double width;
  final bool playing;

  static const _speed = [1, 2, 3, 2];
  static const _phase = [0.0, 1.3, 2.4, 0.7];
  static const _rest = [0.45, 0.8, 0.6, 0.35];

  @override
  Widget build(BuildContext context) {
    final tone = color ?? context.c.accent;
    Widget bars(double t) => SizedBox(
      height: height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) SizedBox(width: width * 0.7),
            Container(
              width: width,
              height: height * (playing ? 0.25 + 0.75 * math.sin(t * math.pi * 2 * _speed[i] + _phase[i]).abs() : _rest[i] * 0.6),
              decoration: BoxDecoration(color: tone, borderRadius: BorderRadius.circular(width)),
            ),
          ],
        ],
      ),
    );
    if (!playing || Motion.off(context)) return ExcludeSemantics(child: bars(0.2));
    return ExcludeSemantics(
      child: Looping(duration: const Duration(milliseconds: 2400), builder: (context, t, _) => bars(t)),
    );
  }
}

class _LiveDot extends StatelessWidget {
  const _LiveDot({this.color, this.size = 8});

  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? context.c.ok;
    return Looping(
      duration: const Duration(milliseconds: 1600),
      builder: (context, t, _) => SizedBox(
        width: size * 2.2,
        height: size * 2.2,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: size * (1 + 1.2 * t),
              height: size * (1 + 1.2 * t),
              decoration: BoxDecoration(
                color: tone.withValues(alpha: 0.35 * (1 - t)),
                shape: BoxShape.circle,
              ),
            ),
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.label, required this.onTap, this.icon, this.solid = false});

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fg = solid ? c.accent : Colors.white;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        radius: 99,
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: solid ? Colors.white : Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(99),
            border: solid ? null : Border.all(color: Colors.white.withValues(alpha: 0.4)),
            boxShadow: solid ? [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 12, offset: const Offset(0, 4))] : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 6)],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.labelLarge?.copyWith(color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TogetherPanel extends StatelessWidget {
  const TogetherPanel({super.key, this.watch = false});

  final bool watch;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final name = _partnerOf(store);
    final active = store.solo ? null : store.activeListen;
    final l = active != null && watching(store.trackOf(active)) == watch ? active : null;
    final track = store.trackOf(l);
    final status = l?.s('status') ?? '';
    final pending = l == null ? null : store.pendingRequestForMe;
    final outgoing = l == null ? null : store.myOpenRequest;
    final live = track != null && (status == MusicKeys.playing || status == MusicKeys.paused);
    final lastNo = store.solo || l != null ? null : store.recentDecline;
    final declined = lastNo != null && watching(store.trackOf(lastNo)) == watch ? lastNo : null;
    final shows = watch;
    final icon = shows ? Icons.live_tv_rounded : Icons.headphones_rounded;
    final verb = shows ? 'watch' : 'listen';
    const white = Colors.white;
    final soft = Colors.white.withValues(alpha: 0.88);

    late final String key;
    late final String title;
    late final String body;
    Widget? extra;
    List<Widget> actions = const [];

    if (store.solo) {
      key = 'solo';
      title = shows ? 'Your watch list' : 'Your soundtrack';
      body = shows
          ? 'Save the films, shows and videos you want to see. YouTube plays right here. Netflix, Prime Video and other apps open in their own apps.'
          : 'Save the songs that matter to you. YouTube and YouTube Music play right here. Spotify and Apple Music open in their own apps.';
    } else if (pending != null && track != null) {
      key = 'pending';
      title = '$name wants to $verb';
      body = !shows
          ? '$name wants to listen to ${track.title} with you. Say yes and both phones count down and start together.'
          : (syncsLive(track)
                ? '$name wants to watch ${track.title} with you. Say yes and it plays on both phones in step.'
                : '$name wants to watch ${track.title} with you. Say yes, open it in ${trackService(track).known ? trackService(track).label : 'the browser'}, and Ourly counts you both in.');
      extra = _MiniTrack(track: track);
      actions = [
        _GlassButton(
          label: 'Accept',
          icon: icon,
          solid: true,
          onTap: () {
            Haptic.success();
            store.acceptListen(pending);
          },
        ),
        _GlassButton(
          label: 'Not now',
          onTap: () {
            store.declineListen(pending);
            toast(context, 'Okay. Maybe later.');
          },
        ),
      ];
    } else if (outgoing != null && track != null) {
      key = 'waiting';
      title = 'Waiting for $name';
      body = shows && !syncsLive(track)
          ? 'Waiting for $name to answer. When they say yes, you both open it and Ourly counts you in.'
          : 'Waiting for $name to answer. When they say yes, both phones count down and start at the same moment.';
      extra = _MiniTrack(track: track);
      actions = [_GlassButton(label: 'Cancel', icon: Icons.close_rounded, onTap: () => store.endListen(outgoing))];
    } else if (live) {
      final remote = shows && !playsHere(trackLink(track));
      final getReady = remote && l?.data['ready'] == true;
      key = 'live';
      title = '${_doing(track)} with $name';
      body = getReady
          ? 'Open it in ${trackService(track).known ? trackService(track).label : 'the browser'}, pause at the start, then start together.'
          : status == MusicKeys.paused
          ? 'Paused for you both. Open the player to carry on.'
          : remote
          ? 'Watching in ${trackService(track).known ? trackService(track).label : 'the browser'}. Keep the remote open to pause together.'
          : (trackService(track).playsInOurly && inAppPlayback
                ? 'Playing on both phones. Pause or skip and $name follows.'
                : 'Playing in ${trackService(track).label} on both phones. Pausing on one phone will not pause the other.');
      extra = _MiniTrack(track: track, playing: status == MusicKeys.playing);
      actions = [
        _GlassButton(
          label: remote ? 'Open remote' : 'Open player',
          icon: remote ? Icons.settings_remote_rounded : Icons.graphic_eq_rounded,
          solid: true,
          onTap: () => openListenPlayer(context),
        ),
        _GlassButton(label: 'End', onTap: () => endListening(context, l)),
      ];
    } else if (watch) {
      key = 'idle-watch';
      title = 'Watch together';
      body = declined != null
          ? '$name said not now. Try again later, or pick something else.'
          : 'Pick a film, show or video and $name gets a request. YouTube plays in step on both phones. For Netflix and other apps, Ourly counts you in and pauses you together.';
      actions = [
        _GlassButton(label: 'Choose a show', icon: Icons.movie_outlined, solid: true, onTap: () => chooseShowToShare(context)),
        _GlassButton(label: 'How it works', icon: Icons.help_outline_rounded, onTap: () => showWatchHelp(context)),
      ];
    } else {
      key = 'idle';
      title = 'Listen together';
      body = declined != null
          ? '$name said not now. Try again later, or pick another song.'
          : 'Pick a song and $name gets a request. When they say yes, both phones count down and start at the same moment.';
      actions = [
        _GlassButton(label: 'Choose a song', icon: Icons.queue_music_rounded, solid: true, onTap: () => chooseSongToShare(context)),
        _GlassButton(label: 'How it works', icon: Icons.help_outline_rounded, onTap: () => showListenHelp(context)),
      ];
    }

    final content = Column(
      key: ValueKey(key),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
              alignment: Alignment.center,
              child: live
                  ? _Equaliser(color: white, height: 18, playing: status == MusicKeys.playing)
                  : (pending != null ? Pulse(child: Icon(icon, color: white, size: 24)) : Icon(icon, color: white, size: 24)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.tt.titleLarge?.copyWith(color: white),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(body, style: context.tt.bodyMedium?.copyWith(color: soft)),
        if (extra != null) ...[const SizedBox(height: 14), extra],
        if (actions.isNotEmpty) ...[const SizedBox(height: 14), Wrap(spacing: 10, runSpacing: 10, children: actions)],
      ],
    );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.shift(-16), c.accent, Color.lerp(c.accent, c.secondary, 0.32)!],
        ),
        boxShadow: [BoxShadow(color: c.accent.withValues(alpha: 0.3), blurRadius: 30, offset: const Offset(0, 12), spreadRadius: -8)],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned.fill(child: _FloatingNotes(film: shows)),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: AnimatedSize(
                duration: Motion.off(context) ? Duration.zero : Motion.medium,
                curve: Motion.curve,
                alignment: Alignment.topCenter,
                child: AnimatedSwitcher(duration: Motion.off(context) ? Duration.zero : Motion.medium, child: content),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingNotes extends StatelessWidget {
  const _FloatingNotes({this.film = false});

  final bool film;

  static const _notes = [
    (0.86, 0.18, 30.0, Icons.music_note_rounded, 0.0),
    (0.72, 0.62, 22.0, Icons.audiotrack_rounded, 0.35),
    (0.94, 0.78, 18.0, Icons.music_note_rounded, 0.7),
  ];

  static const _films = [
    (0.86, 0.18, 30.0, Icons.movie_outlined, 0.0),
    (0.72, 0.62, 22.0, Icons.local_movies_outlined, 0.35),
    (0.94, 0.78, 18.0, Icons.star_rounded, 0.7),
  ];

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) => Looping(
          duration: const Duration(seconds: 7),
          builder: (context, t, _) => Stack(
            children: [
              for (final (x, y, size, icon, phase) in film ? _films : _notes)
                Positioned(
                  left: box.maxWidth * x - size / 2,
                  top: box.maxHeight * y - size / 2 + math.sin((t + phase) * math.pi * 2) * 6,
                  child: Transform.rotate(
                    angle: math.sin((t + phase) * math.pi * 2) * 0.18,
                    child: Icon(icon, size: size, color: Colors.white.withValues(alpha: 0.16)),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _MiniTrack extends StatelessWidget {
  const _MiniTrack({required this.track, this.playing = false});

  final Item track;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final artist = track.s('artist');
    final service = trackService(track);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(18)),
      child: Row(
        children: [
          TrackCover.of(track, size: 46, radius: 12),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.titleSmall?.copyWith(color: Colors.white),
                ),
                Text(
                  [if (artist.isNotEmpty) artist, service.label].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.8)),
                ),
              ],
            ),
          ),
          if (playing) ...[const SizedBox(width: 8), const _Equaliser(color: Colors.white, height: 14, width: 3), const SizedBox(width: 6)],
        ],
      ),
    );
  }
}

class _AddForm extends StatefulWidget {
  const _AddForm({this.item, this.url, this.playlist, required this.onImport});

  final Item? item;
  final String? url;
  final String? playlist;
  final ValueChanged<String> onImport;

  @override
  State<_AddForm> createState() => _AddFormState();
}

class _AddFormState extends State<_AddForm> {
  late final _url = TextEditingController(text: widget.item?.s('url') ?? widget.url ?? '');
  late final _title = TextEditingController(text: widget.item?.title ?? '');
  late final _artist = TextEditingController(text: widget.item?.s('artist') ?? '');
  late final _note = TextEditingController(text: widget.item?.s('note') ?? '');
  late final Set<String> _lists = widget.item?.strings('lists').toSet() ?? {widget.playlist ?? MusicKeys.current};
  int _many = 0;
  MusicLink _link = MusicLink.none;
  String _image = '';
  bool _loading = false;
  bool _missed = false;
  bool _titleTouched = false;
  bool _artistTouched = false;
  Timer? _debounce;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    if (item != null) {
      _titleTouched = true;
      _artistTouched = item.s('artist').isNotEmpty;
      _image = item.s('image');
      _link = parseLink(item.s('url'));
    } else if (_url.text.isNotEmpty) {
      _parse(_url.text);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _url.dispose();
    _title.dispose();
    _artist.dispose();
    _note.dispose();
    super.dispose();
  }

  void _import(String text) {
    Navigator.of(context).pop();
    widget.onImport(text.replaceAllMapped(RegExp(r'(?<=\S)(https?://)'), (m) => '\n${m[1]}'));
  }

  void _parse(String text) {
    final many = RegExp(r'https?://|spotify:', caseSensitive: false).allMatches(text).length;
    if (many != _many) setState(() => _many = many);
    final link = parseLink(text);
    if (link.url == _link.url) {
      setState(() {});
      return;
    }
    _debounce?.cancel();
    _request++;
    setState(() {
      _link = link;
      _missed = false;
      _loading = false;
      _image = link.thumbnail;
      if (!_titleTouched) _title.text = link.title;
      if (!_artistTouched) _artist.text = '';
    });
    if (!link.valid || link.service == MusicService.other) return;
    if (!link.service.fetches) return;
    setState(() => _loading = true);
    _debounce = Timer(const Duration(milliseconds: 350), () => _fetch(link));
  }

  Future<void> _fetch(MusicLink link) async {
    final id = ++_request;
    final info = await fetchInfo(link);
    if (!mounted || id != _request) return;
    setState(() {
      _loading = false;
      _missed = info == null;
      if (info == null) return;
      if (!_titleTouched && info.title.isNotEmpty) _title.text = info.title;
      if (!_artistTouched && info.artist.isNotEmpty) _artist.text = info.artist;
      if (info.image.isNotEmpty) _image = info.image;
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
      if (widget.item == null && parseSongList(text).length > 1) {
        _import(text);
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
      toast(context, 'Paste a link from your music app.');
      return;
    }
    final title = _title.text.trim();
    if (title.isEmpty) {
      toast(context, 'Add a title so you both know what it is.');
      return;
    }
    final store = context.read<Store>();
    final item = widget.item;
    final lists = [
      for (final l in const [MusicKeys.current, MusicKeys.alltime])
        if (_lists.contains(l)) l,
      for (final p in store.playlists)
        if (_lists.contains(p.id)) p.id,
      for (final l in widget.item?.strings('lists') ?? const <String>[])
        if (_lists.contains(l) && l != MusicKeys.current && l != MusicKeys.alltime && store.find(l) == null) l,
    ];
    if (item == null) {
      store.addTrack(_link, title: title, artist: _artist.text.trim(), image: _image, lists: lists, note: _note.text.trim());
    } else {
      store.update(item, {
        'url': _link.url,
        'service': _link.service.id,
        'kind': _link.kind,
        'title': title,
        'artist': _artist.text.trim(),
        'image': _image,
        'videoId': _link.videoId,
        'listId': _link.listId,
        'lists': lists,
        'note': _note.text.trim(),
        'auto': null,
      });
    }
    Haptic.success();
    Navigator.of(context).pop();
    toast(context, item != null ? 'Saved' : (store.solo ? 'Saved' : 'Saved. ${_partnerOf(store)} can see it too.'));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final item = widget.item;
    final store = context.read<Store>();
    final link = _link;
    final service = link.service;
    final typed = _url.text.trim().isNotEmpty;

    final Widget detect;
    if (!typed) {
      detect = Wrap(
        key: const ValueKey('hint'),
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final s in const [MusicService.spotify, MusicService.apple, MusicService.ytmusic, MusicService.youtube, MusicService.soundcloud])
            _ServiceChip(s),
          const _ServiceChip(MusicService.other, label: 'Any app'),
        ],
      );
    } else if (_many > 1 && item == null) {
      detect = Row(
        key: const ValueKey('many'),
        children: [
          const IconSquare(Icons.queue_music_rounded, size: 38, solid: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$_many links here', style: context.tt.titleSmall),
                Text('Import them all at once', style: context.tt.bodySmall),
              ],
            ),
          ),
          QuietButton(label: 'Import', onPressed: () => _import(_url.text)),
        ],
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
      final where = !service.known
          ? 'Opens in your browser'
          : (playsHere(link)
                ? 'Plays inside Ourly'
                : (service.playsInOurly && link.playsInOurly ? 'Opens in ${service.label} on this device' : 'Opens in ${service.label}'));
      detect = Row(
        key: ValueKey('ok-${service.id}-${link.kind}'),
        children: [
          IconSquare(service.icon, color: service.color, solid: true, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(service.known ? link.describe : 'A link', style: context.tt.titleSmall),
                Text(link.kind == 'playlist' ? '$where. Shows under Playlists' : where, style: context.tt.bodySmall),
              ],
            ),
          ),
          Icon(Icons.check_circle_rounded, color: c.ok, size: 22),
        ],
      );
    }

    final preview = !link.valid
        ? const SizedBox.shrink(key: ValueKey('none'))
        : Panel(
            key: ValueKey('preview-${_loading ? 'load' : 'done'}'),
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                if (_loading)
                  const Skeleton(width: 64, height: 64, radius: 16)
                else
                  TrackCover(service: service, image: _image, seed: _seedOf(_title.text + _artist.text), size: 64),
                const SizedBox(width: 12),
                Expanded(
                  child: _loading
                      ? const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [Skeleton(width: 170, height: 14), SizedBox(height: 8), Skeleton(width: 110, height: 12)],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _title.text.trim().isEmpty ? 'Add a title below' : _title.text.trim(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.tt.titleSmall?.copyWith(color: _title.text.trim().isEmpty ? c.faint : null),
                            ),
                            if (_artist.text.trim().isNotEmpty)
                              Text(_artist.text.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
                            if (_missed)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text('Could not fetch the details. Type them below.', style: context.tt.bodySmall?.copyWith(color: c.warn)),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InputField(
          controller: _url,
          label: 'Link',
          hint: 'Paste a song, album, playlist or video link',
          icon: Icons.link_rounded,
          keyboard: TextInputType.url,
          capitalization: TextCapitalization.none,
          autofocus: item == null && (widget.url ?? '').isEmpty,
          onChanged: _parse,
          suffix: Padding(
            padding: const EdgeInsets.only(right: 4),
            child: QuietButton(label: 'Paste', icon: Icons.content_paste_rounded, onPressed: _paste),
          ),
        ),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: Motion.off(context) ? Duration.zero : Motion.medium,
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
          child: detect,
        ),
        if (item == null && !typed)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Panel(
              padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
              radius: 18,
              onTap: () => _import(''),
              child: Row(
                children: [
                  Icon(Icons.playlist_add_rounded, color: c.accent, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Import a whole playlist', style: context.tt.titleSmall),
                        Text('Paste many links or song names at once', style: context.tt.bodySmall),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.faint),
                ],
              ),
            ),
          ),
        AnimatedSize(
          duration: Motion.off(context) ? Duration.zero : Motion.medium,
          curve: Motion.curve,
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.only(top: link.valid ? 14 : 0),
            child: AnimatedSwitcher(duration: Motion.off(context) ? Duration.zero : Motion.medium, child: preview),
          ),
        ),
        const SizedBox(height: 18),
        InputField(
          controller: _title,
          label: 'Title',
          hint: link.kind == 'playlist' ? 'Our road trip mix' : 'Song or album name',
          icon: Icons.music_note_outlined,
          onChanged: (_) => setState(() => _titleTouched = true),
        ),
        const SizedBox(height: 14),
        InputField(
          controller: _artist,
          label: link.kind == 'playlist' ? 'Made by' : 'Artist',
          hint: 'Optional',
          icon: Icons.person_outline_rounded,
          capitalization: TextCapitalization.words,
          onChanged: (_) => setState(() => _artistTouched = true),
        ),
        const FieldLabel('Put it in'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Pill(
              label: 'Current favourites',
              icon: Icons.favorite_rounded,
              selected: _lists.contains(MusicKeys.current),
              onTap: () => setState(() => _lists.contains(MusicKeys.current) ? _lists.remove(MusicKeys.current) : _lists.add(MusicKeys.current)),
            ),
            Pill(
              label: 'All-time favourites',
              icon: Icons.favorite_rounded,
              selected: _lists.contains(MusicKeys.alltime),
              onTap: () => setState(() => _lists.contains(MusicKeys.alltime) ? _lists.remove(MusicKeys.alltime) : _lists.add(MusicKeys.alltime)),
            ),
            for (final p in store.playlists)
              Pill(
                label: p.title.isEmpty ? 'Playlist' : p.title,
                icon: Icons.queue_music_rounded,
                selected: _lists.contains(p.id),
                onTap: () => setState(() => _lists.contains(p.id) ? _lists.remove(p.id) : _lists.add(p.id)),
              ),
            Pill(
              label: 'New playlist',
              icon: Icons.add_rounded,
              onTap: () async {
                final name = await askPlaylistName(context);
                if (name == null || !mounted) return;
                final made = store.addPlaylist(name);
                setState(() => _lists.add(made.id));
              },
            ),
          ],
        ),
        const SizedBox(height: 18),
        InputField(
          controller: _note,
          label: 'Note',
          hint: store.solo ? 'Optional. Why it matters' : 'Optional. Why it matters to you two',
          icon: Icons.notes_rounded,
          maxLines: 3,
          minLines: 1,
        ),
        FormActions(
          label: item == null ? 'Save' : 'Save changes',
          onSave: _save,
          onDelete: item == null
              ? null
              : () {
                  store.remove(item);
                  Navigator.of(context).pop();
                  toast(context, 'Removed', action: 'Undo', onAction: () => store.restore(item));
                },
        ),
      ],
    );
  }
}

class _ServiceChip extends StatelessWidget {
  const _ServiceChip(this.service, {this.label});

  final MusicService service;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ink = _tagInk(c, service);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
      decoration: BoxDecoration(
        color: service.color.withValues(alpha: c.dark ? 0.2 : 0.11),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(service.icon, size: 14, color: ink),
          const SizedBox(width: 5),
          Text(label ?? service.label, style: context.tt.labelSmall?.copyWith(color: ink)),
        ],
      ),
    );
  }
}

class _PlayerPage extends StatefulWidget {
  const _PlayerPage({this.trackId, this.listenId});

  final String? trackId;
  final String? listenId;

  @override
  State<_PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<_PlayerPage> {
  yt.YoutubePlayerController? _yt;
  StreamSubscription<yt.YoutubePlayerValue>? _valueSub;
  StreamSubscription<yt.YoutubeVideoState>? _posSub;
  Timer? _tick;
  String _trackId = '';
  double _pos = 0;
  double _dur = 0;
  double? _drag;
  yt.PlayerState _state = yt.PlayerState.unknown;
  DateTime _quiet = DateTime(2000);
  DateTime? _stuckSince;
  DateTime _ownPause = DateTime(2000);
  DateTime _ownPlay = DateTime(2000);
  DateTime _playingSince = DateTime(2000);
  int _lastCount = -1;
  bool _closing = false;
  bool _theatre = false;
  String _startedFor = '';

  bool get _session => widget.listenId != null;

  void _seekTo(double seconds) {
    if (tubeSeek(seconds)) return;
    _run((c) => c.seekTo(seconds: seconds, allowSeekAhead: true));
  }

  void _pauseLocal() {
    _ownPause = DateTime.now().add(const Duration(milliseconds: 1500));
    _run((c) => c.pauseVideo());
  }

  void _playLocal() {
    _ownPlay = DateTime.now().add(const Duration(seconds: 5));
    _run((c) => c.playVideo());
  }

  void _changed(yt.PlayerState was, yt.PlayerState now) {
    if (!_session || _closing || was == now) return;
    final at = DateTime.now();
    final store = context.read<Store>();
    final l = store.find(widget.listenId!);
    if (l == null) return;
    final status = l.s('status');
    final start = l.t('startAt');
    final started = start != null && !start.isAfter(at);
    final settled = at.difference(_playingSince) > const Duration(milliseconds: 800);
    if (now == yt.PlayerState.playing) _playingSince = at;
    if (now == yt.PlayerState.paused && was == yt.PlayerState.playing && settled && at.isAfter(_ownPause) && status == MusicKeys.playing && started) {
      _quiet = at.add(const Duration(milliseconds: 1500));
      store.pauseListen(_pos, l);
    } else if ((now == yt.PlayerState.playing || now == yt.PlayerState.buffering) &&
        was != yt.PlayerState.playing &&
        was != yt.PlayerState.buffering &&
        at.isAfter(_ownPlay) &&
        status == MusicKeys.paused) {
      _lastCount = -1;
      _ownPlay = at.add(const Duration(seconds: 5));
      store.resumeListen(_pos, l);
    }
  }

  void _setTheatre(bool on) {
    if (_theatre == on) return;
    setState(() => _theatre = on);
    SystemChrome.setEnabledSystemUIMode(on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge).catchError((Object _) {});
  }

  bool get _playingLocal => _state == yt.PlayerState.playing || _state == yt.PlayerState.buffering;

  bool get _isList {
    final track = context.read<Store>().find(_trackId);
    return track != null && track.s('videoId').isEmpty && track.s('listId').isNotEmpty;
  }

  @override
  void initState() {
    super.initState();
    final store = context.read<Store>();
    final listen = _session ? store.find(widget.listenId!) : null;
    final track = _session ? store.trackOf(listen) : store.find(widget.trackId ?? '');
    if (_session) {
      _Auto.sessionPages++;
    } else {
      _Auto.soloClose = _closeSelf;
    }
    if (track == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
      return;
    }
    _trackId = track.id;
    final link = trackLink(track);
    if (playsHere(link)) {
      final controller = yt.YoutubePlayerController(
        params: const yt.YoutubePlayerParams(
          showControls: false,
          showFullscreenButton: false,
          pointerEvents: yt.PointerEvents.auto,
          strictRelatedVideos: true,
          enableCaption: false,
          showVideoAnnotations: false,
        ),
      );
      _yt = controller;
      final start = listen == null ? 0.0 : (listen.n('position') ?? 0.0);
      if (link.videoId.isNotEmpty) {
        _run((c) => _session ? c.cueVideoById(videoId: link.videoId, startSeconds: start) : c.loadVideoById(videoId: link.videoId));
      } else {
        _run(
          (c) => _session
              ? c.cuePlaylist(list: [link.listId], listType: yt.ListType.playlist, startSeconds: start)
              : c.loadPlaylist(list: [link.listId], listType: yt.ListType.playlist),
        );
      }
      _valueSub = controller.listen((v) {
        if (!mounted) return;
        final d = v.metaData.duration.inMilliseconds / 1000;
        final was = _state;
        setState(() {
          _state = v.playerState;
          if (d > 0) _dur = d;
        });
        _changed(was, v.playerState);
      });
      _posSub = controller.videoStateStream.listen((s) {
        if (!mounted) return;
        final p = s.position.inMilliseconds / 1000;
        if ((p - _pos).abs() >= 0.25) setState(() => _pos = p);
      });
    }
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) => _onTick());
  }

  @override
  void dispose() {
    _tick?.cancel();
    _valueSub?.cancel();
    _posSub?.cancel();
    if (_session) {
      _Auto.sessionPages = math.max(0, _Auto.sessionPages - 1);
    } else if (_Auto.soloClose == _closeSelf) {
      _Auto.soloClose = null;
    }
    final c = _yt;
    if (c != null) c.close().catchError((Object _) {});
    if (_theatre) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge).catchError((Object _) {});
    super.dispose();
  }

  void _run(Future<void> Function(yt.YoutubePlayerController c) action) {
    final c = _yt;
    if (c == null) return;
    action(c).catchError((Object _) {});
  }

  void _closeSelf() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    if (route.isCurrent) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).removeRoute(route);
    }
  }

  void _finish(String message) {
    if (_closing) return;
    _closing = true;
    _tick?.cancel();
    _pauseLocal();
    toast(context, message);
    _closeSelf();
  }

  void _onTick() {
    if (!mounted || _closing) return;
    final store = context.read<Store>();
    if (store.find(_trackId) == null) {
      _finish('That song was removed.');
      return;
    }
    if (!_session) {
      final idle = _yt != null && (_state == yt.PlayerState.unknown || _state == yt.PlayerState.unStarted || _state == yt.PlayerState.cued);
      _stuckSince = idle ? (_stuckSince ?? DateTime.now()) : null;
      setState(() {});
      return;
    }
    final l = store.find(widget.listenId!);
    final status = l?.s('status') ?? MusicKeys.ended;
    if (l == null || status == MusicKeys.ended || status == MusicKeys.declined) {
      _finish('${_doing(store.find(_trackId))} together has ended.');
      return;
    }
    final now = DateTime.now();
    final start = l.t('startAt');
    final position = l.n('position') ?? 0;
    if (status == MusicKeys.playing && start != null) {
      final until = start.difference(now);
      if (until > Duration.zero) {
        final count = (until.inMilliseconds / 1000).ceil();
        if (count != _lastCount) {
          _lastCount = count;
          if (count <= 3) Haptic.light();
        }
        if (_yt != null && _playingLocal && now.isAfter(_quiet)) {
          _pauseLocal();
          _seekTo(position);
          _quiet = now.add(const Duration(milliseconds: 800));
        }
        _stuckSince = null;
      } else {
        if (_lastCount > 0) {
          _lastCount = 0;
          Haptic.success();
        }
        final expected = store.listenPosition(l, now);
        final inRange = _dur <= 0 || expected < _dur - 0.8;
        if (_yt == null) {
          _maybeLaunch(l, now.difference(start));
        } else if (inRange && now.isAfter(_quiet)) {
          if (!_playingLocal) {
            final key = l.s('startAt');
            if (!_isList || _startedFor != key) {
              _seekTo(expected);
            }
            _startedFor = key;
            _playLocal();
            _quiet = now.add(const Duration(seconds: 2));
          } else if (_state == yt.PlayerState.playing && !_isList && (_pos - expected).abs() > 2) {
            _seekTo(expected + 0.3);
            _quiet = now.add(const Duration(milliseconds: 2500));
          }
        }
        _stuckSince = _yt != null && !_playingLocal && inRange ? (_stuckSince ?? now) : null;
      }
    } else if (status == MusicKeys.paused && _yt != null && now.isAfter(_quiet)) {
      if (_playingLocal) {
        _pauseLocal();
        _seekTo(position);
        _quiet = now.add(const Duration(seconds: 1));
      } else if (_state == yt.PlayerState.paused && (_pos - position).abs() > 1.5) {
        _seekTo(position);
        _quiet = now.add(const Duration(seconds: 1));
      }
      _stuckSince = null;
    }
    setState(() {});
  }

  void _maybeLaunch(Item l, Duration since) {
    if (!_Auto.launched.add('${l.id}@${l.s('startAt')}')) return;
    if (since > const Duration(seconds: 10)) return;
    final track = context.read<Store>().find(_trackId);
    if (track != null && !watching(track)) openMusicLink(track.s('url'));
  }

  void _toggle() {
    final now = DateTime.now();
    if (!_session) {
      if (_playingLocal) {
        _pauseLocal();
      } else if (_state == yt.PlayerState.ended && !_isList) {
        _seekTo(0);
        _playLocal();
      } else {
        _playLocal();
      }
      return;
    }
    final store = context.read<Store>();
    final l = store.find(widget.listenId!);
    if (l == null) return;
    final status = l.s('status');
    final start = l.t('startAt');
    if (status == MusicKeys.playing && start != null && start.isAfter(now)) return;
    if (status == MusicKeys.playing && !_playingLocal && _stuckSince != null) {
      _seekTo(store.listenPosition(l, now));
      _playLocal();
      return;
    }
    if (status == MusicKeys.playing) {
      final at = _playingLocal ? _pos : store.listenPosition(l, now);
      _pauseLocal();
      _quiet = now.add(const Duration(milliseconds: 1500));
      store.pauseListen(at, l);
    } else {
      var at = _pos;
      if (_state == yt.PlayerState.ended || (_dur > 0 && at >= _dur - 1)) at = 0;
      _lastCount = -1;
      store.resumeListen(at, l);
    }
    Haptic.light();
  }

  void _seek(double seconds) {
    final top = _dur > 0 ? _dur : math.max(seconds, 0.0);
    final target = seconds.clamp(0.0, top).toDouble();
    _seekTo(target);
    setState(() {
      _pos = target;
      _drag = null;
    });
    _quiet = DateTime.now().add(const Duration(seconds: 2));
    if (!_session) return;
    final store = context.read<Store>();
    final l = store.find(widget.listenId!);
    if (l != null) store.seekListen(target, l);
  }

  void _end() {
    final store = context.read<Store>();
    final l = _session ? store.find(widget.listenId!) : null;
    final doing = _doing(store.find(_trackId)).toLowerCase();
    _closing = true;
    _tick?.cancel();
    _pauseLocal();
    if (l != null) store.endListen(l);
    toast(context, 'Stopped $doing together');
    Navigator.of(context).maybePop();
  }

  void _restart() {
    final store = context.read<Store>();
    final l = _session ? store.find(widget.listenId!) : null;
    if (l == null) return;
    _lastCount = -1;
    store.restartListen(l);
    Haptic.success();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final track = store.find(_trackId);
    if (track == null) return Scaffold(backgroundColor: c.bg, body: const SizedBox.shrink());
    final link = trackLink(track);
    final service = link.service;
    final name = _partnerOf(store);
    final l = _session ? store.find(widget.listenId!) : null;
    final status = l?.s('status') ?? '';
    final start = l?.t('startAt');
    final now = DateTime.now();
    final counting = _session && status == MusicKeys.playing && start != null && start.isAfter(now);
    final requested = _session && status == MusicKeys.requested;
    final external = _yt == null;
    final calm = Motion.off(context);
    final width = math.min(MediaQuery.sizeOf(context).width, 560.0);
    final artist = track.s('artist');
    final watch = watching(track);
    final remote = _session && external && watch;
    final theatre = _theatre && !external;
    final doing = _doing(track);
    final app = service.known ? service.label : 'the browser';

    final Widget media = external
        ? Center(
            child: Looping(
              duration: const Duration(seconds: 4),
              builder: (context, t, child) =>
                  Transform.scale(scale: status == MusicKeys.playing && !counting ? 1 + 0.015 * math.sin(t * math.pi * 2) : 1, child: child),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(watch ? 24 : 32),
                  boxShadow: [BoxShadow(color: service.color.withValues(alpha: 0.35), blurRadius: 40, offset: const Offset(0, 18), spreadRadius: -10)],
                ),
                child: watch
                    ? Poster(track: track, width: math.min(width - 120, 360), radius: 24)
                    : TrackCover.of(track, size: math.min(width - 80, 250), radius: 32),
              ),
            ),
          )
        : DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(theatre ? 0 : 22),
              boxShadow: [
                if (!theatre)
                  BoxShadow(
                    color: Colors.black.withValues(alpha: c.dark ? 0.5 : 0.18),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                    spreadRadius: -8,
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(theatre ? 0 : 22),
              child: yt.YoutubePlayer(
                controller: _yt!,
                aspectRatio: 16 / 9,
                backgroundColor: Colors.black,
                autoFullScreen: false,
                enableFullScreenOnVerticalDrag: false,
              ),
            ),
          );

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      child: Row(
        children: [
          RoundButton(icon: Icons.keyboard_arrow_down_rounded, tooltip: 'Close', onTap: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (_session ? '$doing with $name' : 'Now playing').toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.labelSmall?.copyWith(color: c.muted, letterSpacing: 1.1),
                ),
                Text(link.describe, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
              ],
            ),
          ),
          if (!external) ...[RoundButton(icon: Icons.fullscreen_rounded, tooltip: 'Full screen', onTap: () => _setTheatre(true)), const SizedBox(width: 8)],
          RoundButton(icon: Icons.open_in_new_rounded, tooltip: service.known ? 'Open in ${service.label}' : 'Open link', onTap: () => openMusicLink(link.url)),
        ],
      ),
    );

    final left = start == null ? 0 : (start.difference(now).inMilliseconds / 1000).ceil();
    const white = Colors.white;
    final theatreHeader = Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
      child: Row(
        children: [
          RoundButton(icon: Icons.fullscreen_exit_rounded, tooltip: 'Leave full screen', plain: true, color: white, onTap: () => _setTheatre(false)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tt.titleSmall?.copyWith(color: white),
            ),
          ),
          if (_session) ...[
            const SizedBox(width: 10),
            if (counting)
              Text('Starting in $left', style: context.tt.labelMedium?.copyWith(color: white))
            else ...[
              _LiveDot(color: status == MusicKeys.playing ? c.ok : white.withValues(alpha: 0.5), size: 7),
              const SizedBox(width: 6),
              Text('$doing with $name', style: context.tt.labelMedium?.copyWith(color: white.withValues(alpha: 0.85))),
            ],
          ],
        ],
      ),
    );

    Widget slider(Color active, Color rest) => SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 5,
        activeTrackColor: active,
        inactiveTrackColor: rest,
        thumbColor: active,
        overlayColor: active.withValues(alpha: 0.12),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      ),
      child: Slider(
        value: _dur > 0 ? (_drag ?? _pos).clamp(0.0, _dur).toDouble() : 0.0,
        max: _dur > 0 ? _dur : 1.0,
        onChanged: _dur > 0 && !counting ? (v) => setState(() => _drag = v) : null,
        onChangeEnd: _dur > 0 && !counting ? _seek : null,
      ),
    );

    final stuck = _stuckSince != null && now.difference(_stuckSince!) > const Duration(milliseconds: 2500);
    final showPause = _session ? status == MusicKeys.playing && !stuck : _playingLocal;
    final theatreBar = Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 16, 10),
      child: Row(
        children: [
          RoundButton(
            icon: showPause ? Icons.pause_rounded : Icons.play_arrow_rounded,
            tooltip: showPause ? 'Pause' : 'Play',
            filled: true,
            onTap: counting ? null : _toggle,
          ),
          const SizedBox(width: 8),
          RoundButton(icon: Icons.replay_10_rounded, tooltip: 'Back 10 seconds', plain: true, color: white, onTap: counting ? null : () => _seek(_pos - 10)),
          RoundButton(
            icon: Icons.forward_10_rounded,
            tooltip: 'Forward 10 seconds',
            plain: true,
            color: white,
            onTap: counting ? null : () => _seek(_pos + 10),
          ),
          const SizedBox(width: 6),
          Text(_time(_drag ?? _pos), style: context.tt.labelMedium?.copyWith(color: white)),
          Expanded(child: slider(c.accent, white.withValues(alpha: 0.2))),
          Text(_dur > 0 ? _time(_dur) : '--:--', style: context.tt.labelMedium?.copyWith(color: white.withValues(alpha: 0.7))),
        ],
      ),
    );

    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        slider(c.accent, c.ink.withValues(alpha: 0.1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Row(
            children: [
              Text(_time(_drag ?? _pos), style: context.tt.labelMedium?.copyWith(color: c.muted)),
              const Spacer(),
              Text(_dur > 0 ? _time(_dur) : '--:--', style: context.tt.labelMedium?.copyWith(color: c.muted)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (!_session && _isList) ...[
              RoundButton(icon: Icons.skip_previous_rounded, tooltip: 'Previous', size: 44, plain: true, onTap: () => _run((c) => c.previousVideo())),
              const SizedBox(width: 8),
            ],
            RoundButton(icon: Icons.replay_10_rounded, tooltip: 'Back 10 seconds', size: 52, onTap: counting ? null : () => _seek(_pos - 10)),
            const SizedBox(width: 20),
            Semantics(
              button: true,
              label: showPause ? 'Pause' : 'Play',
              excludeSemantics: true,
              child: Pressable(
                radius: 99,
                onTap: counting ? null : _toggle,
                child: Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    gradient: c.gradient,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: c.accent.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10))],
                  ),
                  alignment: Alignment.center,
                  child: _state == yt.PlayerState.buffering && showPause
                      ? const Loader(color: Colors.white)
                      : AnimatedSwitcher(
                          duration: calm ? Duration.zero : Motion.fast,
                          transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                          child: Icon(showPause ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(showPause), color: Colors.white, size: 40),
                        ),
                ),
              ),
            ),
            const SizedBox(width: 20),
            RoundButton(icon: Icons.forward_10_rounded, tooltip: 'Forward 10 seconds', size: 52, onTap: counting ? null : () => _seek(_pos + 10)),
            if (!_session && _isList) ...[
              const SizedBox(width: 8),
              RoundButton(icon: Icons.skip_next_rounded, tooltip: 'Next', size: 44, plain: true, onTap: () => _run((c) => c.nextVideo())),
            ],
          ],
        ),
      ],
    );

    final finished = _state == yt.PlayerState.ended && !_isList;
    final nowPlaying = Column(
      key: const ValueKey('now'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stuck && !external) ...[
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
            decoration: BoxDecoration(
              color: c.tintOf(c.accent),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.accent.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Pulse(child: Icon(Icons.touch_app_rounded, color: c.accent, size: 26)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tap the video to start', style: context.tt.titleSmall),
                      Text(
                        _session
                            ? 'Your browser needs one tap on the video before it plays sound. After that it stays in step with $name.'
                            : 'Your browser needs one tap on the video before it plays sound.',
                        style: context.tt.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.headlineSmall),
        if (artist.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tt.bodyLarge?.copyWith(color: c.muted),
            ),
          ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: ServiceTag(service: service, kind: link.kind),
        ),
        const SizedBox(height: 16),
        if (requested)
          Callout(icon: Icons.hourglass_top_rounded, title: 'Waiting for $name to answer.', body: 'It starts on both phones once they say yes.')
        else if (!external)
          controls
        else if (remote)
          WatchRemote(listenId: widget.listenId!, trackId: track.id)
        else if (_session)
          _ExternalNote(track: track, started: start != null && !start.isAfter(now), onRestart: _restart),
        if (_session && finished && status == MusicKeys.playing) ...[
          const SizedBox(height: 14),
          PrimaryButton(label: 'Play again together', icon: Icons.replay_rounded, onPressed: _restart),
        ],
        if (_session && !requested) ...[
          const SizedBox(height: 18),
          if (!remote) ...[_SessionStrip(status: status, external: external, start: start, watch: watch), const SizedBox(height: 10)],
          Center(
            child: QuietButton(label: 'End ${doing.toLowerCase()} together', icon: Icons.stop_circle_outlined, color: c.bad, onPressed: _end),
          ),
        ] else if (!_session && !store.solo) ...[
          const SizedBox(height: 22),
          SecondaryButton(
            label: watch ? 'Watch together with $name' : 'Listen together with $name',
            icon: _togetherIcon(track),
            onPressed: () => askToListen(context, track),
          ),
        ],
      ],
    );

    final String line;
    if (remote) {
      line = 'Press play in $app when it reaches zero.';
    } else if (external) {
      line = 'Opens in ${service.label} on both phones at the same moment.';
    } else {
      line = 'Starts on both phones at the same moment.';
    }

    return PopScope(
      canPop: !theatre,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _setTheatre(false);
      },
      child: Scaffold(
        backgroundColor: theatre ? Colors.black : c.bg,
        body: Backdrop(
          child: ColoredBox(
            color: theatre ? Colors.black : Colors.transparent,
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: theatre ? double.infinity : 560),
                  child: Column(
                    children: [
                      KeyedSubtree(key: const ValueKey('head'), child: theatre ? theatreHeader : header),
                      Flexible(
                        key: const ValueKey('media'),
                        flex: theatre ? 1 : 0,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: theatre ? 0 : pagePad),
                          child: Center(child: media),
                        ),
                      ),
                      Flexible(
                        key: const ValueKey('body'),
                        flex: theatre ? 0 : 1,
                        fit: FlexFit.tight,
                        child: theatre
                            ? theatreBar
                            : SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(pagePad, 22, pagePad, 28),
                                child: AnimatedSwitcher(
                                  duration: calm ? Duration.zero : Motion.slow,
                                  switchInCurve: Motion.curve,
                                  child: counting
                                      ? _Countdown(key: const ValueKey('count'), startAt: start, title: track.title, icon: _togetherIcon(track), line: line)
                                      : nowPlaying,
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExternalNote extends StatelessWidget {
  const _ExternalNote({required this.track, required this.started, required this.onRestart});

  final Item track;
  final bool started;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.read<Store>();
    final name = _partnerOf(store);
    final link = trackLink(track);
    final service = link.service;
    final browser = service.playsInOurly;
    final app = browser ? 'your browser' : service.label;
    final lead = browser
        ? 'Playing in your browser. This device cannot play inside Ourly, so pausing here will not pause $name.'
        : 'Playing in ${service.label} on both phones. Pausing on one phone will not pause the other.';
    final detail = browser
        ? 'Each device plays its own copy. Start again together if you drift apart.'
        : 'Each phone plays its own copy, so you each need the ${service.label} app signed in to your own account. If it does not start by itself, press play together.';
    return Panel(
      color: c.tintOf(service.color),
      borderColor: service.color.withValues(alpha: 0.25),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconSquare(service.icon, color: service.color, solid: true, size: 38),
              const SizedBox(width: 12),
              Expanded(child: Text(started ? lead : 'Getting ready to open $app.', style: context.tt.titleSmall?.copyWith(height: 1.35))),
            ],
          ),
          const SizedBox(height: 10),
          Text(detail, style: context.tt.bodySmall?.copyWith(color: c.ink.withValues(alpha: 0.72))),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: browser ? 'Open again' : 'Open ${service.label}',
                  icon: Icons.open_in_new_rounded,
                  height: 46,
                  onPressed: () => openMusicLink(link.url),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PrimaryButton(label: 'Start again', icon: Icons.replay_rounded, height: 46, onPressed: onRestart),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SessionStrip extends StatelessWidget {
  const _SessionStrip({required this.status, required this.external, required this.start, this.watch = false});

  final String status;
  final bool external;
  final DateTime? start;
  final bool watch;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.read<Store>();
    final name = _partnerOf(store);
    final paused = status == MusicKeys.paused;
    final subtitle = external
        ? (start == null ? 'Starting soon' : 'Started together at ${clock(start!.toLocal())}')
        : (paused ? 'Press play and you both start again.' : 'In step. Pause or skip and $name follows.');
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
      decoration: BoxDecoration(
        color: c.dark ? Colors.white.withValues(alpha: 0.06) : Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.edge),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 58,
            height: 36,
            child: Stack(
              children: [
                Positioned(left: 0, child: PersonAvatar(me: true, size: 36)),
                Positioned(left: 22, child: PersonAvatar(me: false, size: 36)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(paused ? 'Paused for you both' : '${watch ? 'Watching' : 'Listening'} with $name', style: context.tt.titleSmall),
                Text(subtitle, style: context.tt.bodySmall),
              ],
            ),
          ),
          if (paused) Icon(Icons.pause_circle_filled_rounded, color: c.muted) else _LiveDot(color: c.ok),
        ],
      ),
    );
  }
}

class _Countdown extends StatefulWidget {
  const _Countdown({super.key, required this.startAt, required this.title, required this.line, this.icon = Icons.headphones_rounded});

  final DateTime startAt;
  final String title;
  final String line;
  final IconData icon;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> with SingleTickerProviderStateMixin {
  late final AnimationController _frames = AnimationController(vsync: this, duration: const Duration(seconds: 1));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.off(context)) {
      _frames.stop();
    } else if (!_frames.isAnimating) {
      _frames.repeat();
    }
  }

  @override
  void dispose() {
    _frames.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final calm = Motion.off(context);
    return AnimatedBuilder(
      animation: _frames,
      builder: (context, _) {
        final left = math.max(0.0, widget.startAt.difference(DateTime.now()).inMilliseconds / 1000);
        final n = left.ceil();
        final frac = left - left.floor();
        return Semantics(
          liveRegion: true,
          label: n <= 3 ? 'Starting in $n' : 'Get ready',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Starting together', style: context.tt.titleMedium?.copyWith(color: c.muted)),
              const SizedBox(height: 18),
              SizedBox.square(
                dimension: 200,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size.square(200),
                      painter: _Sweep(progress: calm ? 1 : (frac == 0 ? 1 : frac), color: c.accent, track: c.ink.withValues(alpha: 0.08)),
                    ),
                    AnimatedSwitcher(
                      duration: calm ? Duration.zero : const Duration(milliseconds: 420),
                      switchInCurve: Curves.easeOutBack,
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: ScaleTransition(scale: Tween<double>(begin: 1.7, end: 1).animate(a), child: child),
                      ),
                      child: n <= 3
                          ? Text(
                              '${math.max(n, 1)}',
                              key: ValueKey(n),
                              style: Fonts.display(size: 128, color: c.ink, height: 1),
                            )
                          : Column(
                              key: const ValueKey('ready'),
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Pulse(child: Icon(widget.icon, size: 56, color: c.accent)),
                                const SizedBox(height: 8),
                                Text('Get ready', style: context.tt.titleMedium),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(widget.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.tt.titleLarge),
              const SizedBox(height: 6),
              Text(widget.line, textAlign: TextAlign.center, style: context.tt.bodySmall),
            ],
          ),
        );
      },
    );
  }
}

class _Sweep extends CustomPainter {
  _Sweep({required this.progress, required this.color, required this.track});

  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(6);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = track,
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_Sweep old) => old.progress != progress || old.color != color || old.track != track;
}

class ListeningBar extends StatefulWidget {
  const ListeningBar({super.key});

  @override
  State<ListeningBar> createState() => _ListeningBarState();
}

class _ListeningBarState extends State<ListeningBar> {
  Timer? _wake;
  String _wakeKey = '';

  @override
  void dispose() {
    _wake?.cancel();
    super.dispose();
  }

  void _scheduleWake(Item l) {
    final start = l.t('startAt');
    final key = '${l.id}@${l.s('startAt')}';
    if (start == null || key == _wakeKey) return;
    _wakeKey = key;
    _wake?.cancel();
    final left = start.difference(DateTime.now());
    if (left <= Duration.zero) return;
    _wake = Timer(left + const Duration(milliseconds: 50), () {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    _Auto.check(context, store);
    final l = store.solo || !store.signedIn ? null : store.activeListen;
    final status = l?.s('status') ?? '';
    final track = l != null && (status == MusicKeys.playing || status == MusicKeys.paused) ? store.trackOf(l) : null;
    if (l != null && track != null) _scheduleWake(l);
    final calm = Motion.off(context);
    return AnimatedSwitcher(
      duration: calm ? Duration.zero : Motion.medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, a) => SizeTransition(
        sizeFactor: a,
        alignment: Alignment.bottomCenter,
        child: FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.5), end: Offset.zero).animate(a),
            child: child,
          ),
        ),
      ),
      child: track == null || l == null ? const SizedBox.shrink(key: ValueKey('none')) : _BarBody(key: ValueKey(l.id), listen: l, track: track),
    );
  }
}

class _BarBody extends StatelessWidget {
  const _BarBody({super.key, required this.listen, required this.track});

  final Item listen;
  final Item track;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.read<Store>();
    final name = _partnerOf(store);
    final status = listen.s('status');
    final start = listen.t('startAt');
    final waiting = status == MusicKeys.playing && start != null && start.isAfter(DateTime.now());
    final playing = status == MusicKeys.playing && !waiting;
    final doing = _doing(track);
    final getReady = status == MusicKeys.paused && listen.data['ready'] == true;
    final subtitle = waiting
        ? 'Starting together with $name'
        : (getReady ? 'Getting ready with $name' : (status == MusicKeys.paused ? 'Paused · $doing with $name' : '$doing with $name'));
    return Semantics(
      button: true,
      label: '${track.title}, $subtitle. Opens the player.',
      child: Pressable(
        radius: 22,
        onTap: () => openListenPlayer(context),
        child: Frosted(
          strong: true,
          radius: BorderRadius.circular(22),
          padding: const EdgeInsets.fromLTRB(7, 7, 6, 7),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(gradient: c.gradient, borderRadius: BorderRadius.circular(14)),
                alignment: Alignment.center,
                child: _Equaliser(color: Colors.white, height: 18, width: 3.2, playing: playing),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
                  ],
                ),
              ),
              RoundButton(
                icon: Icons.close_rounded,
                tooltip: 'End ${doing.toLowerCase()} together',
                size: 36,
                plain: true,
                onTap: () => endListening(context, listen),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MusicCard extends StatelessWidget {
  const MusicCard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    _Auto.check(context, store);
    final c = context.c;
    const fg = Colors.white;
    final tracks = store.tracks;
    final count = tracks.length;
    final film = watching(store.trackOf(store.activeListen));
    final pending = store.solo || film ? null : store.pendingRequestForMe;
    final live = !store.solo && !film && store.listeningLive;
    final name = _partnerOf(store);
    final subtitle = count == 0
        ? (store.solo ? 'Save the songs that matter to you' : 'Save songs and listen at the same moment')
        : [
            count == 1 ? '1 saved song' : '$count saved songs',
            if (store.playlists.isNotEmpty) store.playlists.length == 1 ? '1 playlist' : '${store.playlists.length} playlists',
          ].join(' · ');
    return Semantics(
      button: true,
      label: ['Music together', subtitle, if (pending != null) '$name wants to listen with you'].join(', '),
      excludeSemantics: true,
      child: Pressable(
        radius: 26,
        onTap: () => open(context, const MusicScreen()),
        child: Container(
          constraints: const BoxConstraints(minHeight: 156),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [c.shift(-16), c.accent, Color.lerp(c.accent, c.secondary, 0.32)!],
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [BoxShadow(color: c.accent.withValues(alpha: 0.3), blurRadius: 24, offset: const Offset(0, 10), spreadRadius: -6)],
          ),
          child: Grainy(
            radius: BorderRadius.circular(26),
            amount: 0.14,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: CustomPaint(
                painter: Doodle(seed: 11, color: fg.withValues(alpha: 0.1)),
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
                              decoration: BoxDecoration(color: fg.withValues(alpha: 0.14), shape: BoxShape.circle),
                              alignment: Alignment.center,
                              child: live ? const _Equaliser(color: fg, height: 15, width: 2.8) : const Icon(Icons.headphones_rounded, size: 19, color: fg),
                            ),
                            SizedBox(height: pending != null || live ? 14 : 34),
                            Text(
                              'Music together',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.tt.titleMedium?.copyWith(fontSize: 17, fontWeight: FontWeight.w800, letterSpacing: -0.3, color: fg),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.tt.bodySmall?.copyWith(color: fg.withValues(alpha: 0.78)),
                            ),
                            if (pending != null || live) ...[
                              const SizedBox(height: 8),
                              _Badge(label: pending != null ? '$name wants to listen' : 'Listening now', fg: fg, hot: pending != null),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      _CoverStack(tracks: tracks.take(3).toList(), ring: fg),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.fg, this.hot = false});

  final String label;
  final Color fg;
  final bool hot;

  @override
  Widget build(BuildContext context) {
    final light = fg == Colors.white;
    final bg = hot ? (light ? Colors.white : Bold.ink) : fg.withValues(alpha: 0.16);
    final ink = hot ? (light ? context.c.accent : Colors.white) : fg;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hot) _LiveDot(color: context.c.accent, size: 6) else Icon(Icons.graphic_eq_rounded, size: 13, color: ink),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.tt.labelSmall?.copyWith(color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverStack extends StatelessWidget {
  const _CoverStack({required this.tracks, required this.ring});

  final List<Item> tracks;
  final Color ring;

  static const _size = 64.0;
  static const _step = 30.0;

  @override
  Widget build(BuildContext context) {
    final covers = tracks.isEmpty
        ? [
            for (final (i, s) in const [MusicService.spotify, MusicService.youtube, MusicService.apple].indexed)
              TrackCover(service: s, image: '', seed: i * 17, size: _size, radius: 18),
          ]
        : [for (final t in tracks) TrackCover.of(t, size: _size, radius: 18)];
    final n = covers.length;
    return ExcludeSemantics(
      child: SizedBox(
        width: _size + _step * (n - 1) + 8,
        height: _size + 26,
        child: Looping(
          duration: const Duration(seconds: 6),
          builder: (context, t, _) => Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = n - 1; i >= 0; i--)
                Positioned(
                  left: _step * i,
                  top: 10 + (i.isOdd ? 10 : 0) + math.sin((t + i * 0.3) * math.pi * 2) * 2.5,
                  child: FadeIn(
                    index: i,
                    child: Transform.rotate(
                      angle: (i - (n - 1) / 2) * 0.14,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: ring.withValues(alpha: 0.85), width: 2),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 12, offset: const Offset(0, 6))],
                        ),
                        child: covers[i],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ListenRequestCard extends StatelessWidget {
  const ListenRequestCard({super.key, this.padding = const EdgeInsets.only(bottom: 14)});

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    _Auto.check(context, store);
    final l = store.solo || !store.signedIn ? null : store.pendingRequestForMe;
    final track = store.trackOf(l);
    final calm = Motion.off(context);
    return AnimatedSwitcher(
      duration: calm ? Duration.zero : Motion.medium,
      switchInCurve: Motion.curve,
      transitionBuilder: (child, a) => SizeTransition(
        sizeFactor: a,
        alignment: Alignment.topCenter,
        child: FadeTransition(opacity: a, child: child),
      ),
      child: l == null || track == null
          ? const SizedBox.shrink(key: ValueKey('none'))
          : Padding(
              key: ValueKey(l.id),
              padding: padding,
              child: _RequestBody(listen: l, track: track),
            ),
    );
  }
}

class _RequestBody extends StatelessWidget {
  const _RequestBody({required this.listen, required this.track});

  final Item listen;
  final Item track;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final store = context.read<Store>();
    final name = store.nameOf(listen.s('by'));
    final link = trackLink(track);
    final service = link.service;
    final artist = track.s('artist');
    final watch = watching(track);
    final how = playsHere(link)
        ? 'Plays inside Ourly on both phones.'
        : watch
        ? 'You each open it in ${service.known ? service.label : 'the browser'}, then Ourly counts you in together.'
        : (service.playsInOurly
              ? 'Opens in your browser at the same moment.'
              : 'Opens in ${service.label} on both phones at the same moment. You each need the app and your own account.');
    return Panel(
      color: c.tintOf(c.accent),
      borderColor: c.accent.withValues(alpha: 0.24),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  TrackCover.of(track, size: 58, radius: 16),
                  Positioned(
                    right: -6,
                    bottom: -6,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        gradient: c.gradient,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.dark ? c.surface : Colors.white, width: 2),
                      ),
                      alignment: Alignment.center,
                      child: Pulse(child: Icon(_togetherIcon(track), size: 13, color: Colors.white)),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(watch ? 'WATCH TOGETHER' : 'LISTEN TOGETHER', style: context.tt.labelSmall?.copyWith(color: c.accent, letterSpacing: 1.1)),
                    const SizedBox(height: 2),
                    Text(
                      '$name wants to ${watch ? 'watch' : 'listen to'} ${track.title} with you',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: context.tt.titleSmall?.copyWith(fontSize: 15, height: 1.3),
                    ),
                    if (artist.isNotEmpty) Text('$artist · ${service.label}', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  label: 'Accept',
                  icon: _togetherIcon(track),
                  height: 46,
                  onPressed: () {
                    Haptic.success();
                    store.acceptListen(listen);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SecondaryButton(
                  label: 'Not now',
                  height: 46,
                  onPressed: () {
                    store.declineListen(listen);
                    toast(context, 'Okay. Maybe later.');
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(how, textAlign: TextAlign.center, style: context.tt.bodySmall),
        ],
      ),
    );
  }
}
