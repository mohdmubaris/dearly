import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/models.dart';
import '../data/music.dart';
import '../data/store.dart';
import '../services/links.dart';
import '../ui/anim.dart';
import '../ui/art.dart';
import '../ui/kit.dart';
import '../ui/style.dart';
import 'music.dart';

const _suggestions = ['Road trip', 'Kitchen dances', 'Rainy days', 'Our wedding', 'Late night', 'Workout'];

Future<String?> askPlaylistName(BuildContext context, {String initial = ''}) => showSheet<String>(
  context,
  title: initial.isEmpty ? 'New playlist' : 'Rename playlist',
  subtitle: initial.isEmpty ? 'Give it a name. You can add songs right after.' : null,
  builder: (_) => _NameForm(initial: initial),
);

class _NameForm extends StatefulWidget {
  const _NameForm({required this.initial});

  final String initial;

  @override
  State<_NameForm> createState() => _NameFormState();
}

class _NameFormState extends State<_NameForm> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _done() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      toast(context, 'Type a name first.');
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InputField(
          controller: _name,
          label: 'Name',
          hint: 'Road trip',
          icon: Icons.queue_music_rounded,
          autofocus: true,
          capitalization: TextCapitalization.words,
          maxLength: 60,
          onSubmitted: (_) => _done(),
          onChanged: (_) => setState(() {}),
        ),
        if (widget.initial.isEmpty) ...[
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _suggestions)
                Pill(
                  label: s,
                  selected: _name.text.trim() == s,
                  onTap: () => setState(() {
                    _name.text = s;
                    _name.selection = TextSelection.collapsed(offset: s.length);
                  }),
                ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        PrimaryButton(label: widget.initial.isEmpty ? 'Create playlist' : 'Save', onPressed: _done),
      ],
    );
  }
}

Future<void> chooseList(BuildContext context, Item track) => showSheet<void>(
  context,
  title: 'Add to a playlist',
  subtitle: track.title.isEmpty ? null : track.title,
  builder: (_) => _ListPicker(trackId: track.id),
);

class _ListPicker extends StatelessWidget {
  const _ListPicker({required this.trackId});

  final String trackId;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final track = store.find(trackId);
    if (track == null) return const SizedBox.shrink();
    Widget row(String id, String title, IconData icon, String subtitle) {
      final on = store.inList(track, id);
      return RowItem(
        leading: IconSquare(icon, size: 40, solid: on),
        title: title,
        subtitle: subtitle,
        trailing: AnimatedSwitcher(
          duration: Motion.fast,
          child: Icon(on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, key: ValueKey(on), color: on ? c.accent : c.faint),
        ),
        onTap: () {
          Haptic.light();
          if (on) {
            store.removeFromList(track, id);
          } else {
            store.addToList(track, id);
          }
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        RowGroup(
          indent: 68,
          children: [
            row(MusicKeys.current, 'Current favourites', Icons.favorite_rounded, 'On repeat right now'),
            row(MusicKeys.alltime, 'All-time favourites', Icons.favorite_rounded, 'Always yours'),
            for (final p in store.playlists)
              row(p.id, p.title.isEmpty ? 'Playlist' : p.title, Icons.queue_music_rounded, _countLabel(store.tracksIn(p.id).length)),
            RowItem(
              leading: const IconSquare(Icons.add_rounded, size: 40),
              title: 'New playlist',
              onTap: () async {
                final name = await askPlaylistName(context);
                if (name == null) return;
                store.addToList(track, store.addPlaylist(name).id);
              },
            ),
          ],
        ),
        const SizedBox(height: 18),
        PrimaryButton(label: 'Done', onPressed: () => Navigator.of(context).pop()),
      ],
    );
  }
}

String _countLabel(int n) => n == 1 ? '1 song' : '$n songs';

class PlaylistsView extends StatelessWidget {
  const PlaylistsView({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final c = context.c;
    final mine = store.playlists;
    final saved = store.savedPlaylists;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final columns = box.maxWidth >= 600 ? 3 : 2;
            const gap = 12.0;
            final width = (box.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final (i, p) in mine.indexed)
                  SizedBox(
                    width: width,
                    child: FadeIn(
                      index: i,
                      child: _PlaylistTile(playlist: p),
                    ),
                  ),
                SizedBox(
                  width: width,
                  child: FadeIn(index: mine.length, child: const _NewTile()),
                ),
              ],
            );
          },
        ),
        Section(
          title: 'From your apps',
          subtitle: saved.isEmpty ? null : 'Playlists saved as links. They open in their own app.',
          child: saved.isEmpty
              ? Panel(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      IconSquare(Icons.link_rounded, color: c.accent, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text('Paste a playlist link from Spotify, Apple Music, YouTube or any app to keep it here.', style: context.tt.bodySmall),
                      ),
                    ],
                  ),
                )
              : TrackList(tracks: saved),
        ),
      ],
    );
  }
}

class _PlaylistTile extends StatelessWidget {
  const _PlaylistTile({required this.playlist});

  final Item playlist;

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final c = context.c;
    final songs = store.tracksIn(playlist.id);
    final name = playlist.title.isEmpty ? 'Playlist' : playlist.title;
    final by = store.isMine(playlist) ? 'by you' : 'by ${store.partnerFirst}';
    return Semantics(
      button: true,
      label: '$name, ${_countLabel(songs.length)}, $by',
      excludeSemantics: true,
      child: Panel(
        padding: const EdgeInsets.all(10),
        onTap: () => open(context, PlaylistPage(id: playlist.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Mosaic(songs: songs, seed: playlist.id),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 2),
              child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.tt.titleSmall),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                store.solo ? _countLabel(songs.length) : '${_countLabel(songs.length)} · $by',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.tt.bodySmall?.copyWith(color: c.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Mosaic extends StatelessWidget {
  const _Mosaic({required this.songs, required this.seed});

  final List<Item> songs;
  final String seed;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final size = box.maxWidth;
          final Widget art;
          if (songs.length >= 4) {
            final half = size / 2;
            art = Column(
              children: [
                for (var r = 0; r < 2; r++) Row(children: [for (var k = 0; k < 2; k++) TrackCover.of(songs[r * 2 + k], size: half, radius: 0)]),
              ],
            );
          } else if (songs.isNotEmpty) {
            art = TrackCover.of(songs.first, size: size, radius: 0);
          } else {
            art = Container(
              decoration: BoxDecoration(gradient: c.gradient),
              alignment: Alignment.center,
              child: Icon(Icons.queue_music_rounded, size: size * 0.34, color: Colors.white),
            );
          }
          return ClipRRect(borderRadius: BorderRadius.circular(16), child: art);
        },
      ),
    );
  }
}

class _NewTile extends StatelessWidget {
  const _NewTile();

  Future<void> _create(BuildContext context) async {
    final store = context.read<Store>();
    final name = await askPlaylistName(context);
    if (name == null || !context.mounted) return;
    final made = store.addPlaylist(name);
    Haptic.success();
    await open(context, PlaylistPage(id: made.id));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      label: 'New playlist',
      excludeSemantics: true,
      child: Pressable(
        radius: 24,
        onTap: () => _create(context),
        child: DashedBox(
          radius: 24,
          color: c.accent.withValues(alpha: 0.45),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(color: c.tint, borderRadius: BorderRadius.circular(16)),
                    alignment: Alignment.center,
                    child: Icon(Icons.add_rounded, size: 40, color: c.accent),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 2),
                  child: Text('New playlist', maxLines: 1, style: context.tt.titleSmall),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text('Name it, add songs', maxLines: 1, style: context.tt.bodySmall?.copyWith(color: c.muted)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PlaylistPage extends StatelessWidget {
  const PlaylistPage({super.key, required this.id});

  final String id;

  Future<void> _rename(BuildContext context, Item playlist) async {
    final store = context.read<Store>();
    final name = await askPlaylistName(context, initial: playlist.title);
    if (name == null) return;
    store.update(playlist, {'title': name});
  }

  Future<void> _delete(BuildContext context, Item playlist) async {
    final store = context.read<Store>();
    final ok = await confirm(context, title: 'Delete this playlist?', message: 'The songs stay in your music. Only the playlist goes.');
    if (!ok || !context.mounted) return;
    store.remove(playlist);
    Navigator.of(context).pop();
    toast(context, 'Playlist deleted', action: 'Undo', onAction: () => store.restore(playlist));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final playlist = store.find(id);
    if (playlist == null) {
      return const AppPage(
        title: 'Playlist',
        children: [EmptyState(icon: Icons.queue_music_rounded, title: 'This playlist is gone', message: 'It was deleted.')],
      );
    }
    final songs = store.tracksIn(id);
    final by = store.isMine(playlist) ? 'Made by you' : 'Made by ${store.partnerFirst}';
    return AppPage(
      title: playlist.title.isEmpty ? 'Playlist' : playlist.title,
      intro: store.solo ? _countLabel(songs.length) : '${_countLabel(songs.length)} · $by',
      actions: [
        RoundButton(icon: Icons.edit_outlined, tooltip: 'Rename playlist', onTap: () => _rename(context, playlist)),
        RoundButton(icon: Icons.delete_outline_rounded, tooltip: 'Delete playlist', onTap: () => _delete(context, playlist)),
      ],
      bottom: Row(
        children: [
          Expanded(
            child: SecondaryButton(
              label: 'Import',
              icon: Icons.playlist_add_rounded,
              onPressed: () => importSongs(context, playlist: id),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: PrimaryButton(
              label: 'Add a song',
              icon: Icons.add_rounded,
              onPressed: () => addMusic(context, playlist: id),
            ),
          ),
        ],
      ),
      children: [
        if (songs.isEmpty)
          const EmptyState(icon: Icons.queue_music_rounded, title: 'No songs yet', message: 'Add a song, or import a list of songs from any music app.')
        else
          TrackList(tracks: songs, playlist: id),
      ],
    );
  }
}

Future<void> importSongs(BuildContext context, {String? text, String? playlist}) async {
  final store = context.read<Store>();
  final result = await showSheet<(String, int)>(
    context,
    title: 'Import songs',
    subtitle: 'From Spotify, Apple Music, YouTube or any music app.',
    builder: (_) => _ImportForm(text: text ?? '', playlist: playlist),
  );
  if (result == null || !context.mounted) return;
  final (list, count) = result;
  final name = store.listName(list);
  toast(context, count == 1 ? 'Added 1 song to $name' : 'Added $count songs to $name');
  if (list != playlist && store.find(list)?.kind == Kind.playlist) await open(context, PlaylistPage(id: list));
}

class _ImportForm extends StatefulWidget {
  const _ImportForm({required this.text, this.playlist});

  final String text;
  final String? playlist;

  @override
  State<_ImportForm> createState() => _ImportFormState();
}

class _ImportFormState extends State<_ImportForm> {
  late final _text = TextEditingController(text: widget.text);
  final _name = TextEditingController();
  late String _target = widget.playlist ?? 'new';
  late MusicService _searchIn = _favouriteService();

  MusicService _favouriteService() {
    final counts = <MusicService, int>{};
    for (final t in context.read<Store>().tracks) {
      final s = trackService(t);
      if (MusicService.searchable.contains(s)) counts[s] = (counts[s] ?? 0) + 1;
    }
    if (counts.isEmpty) return MusicService.ytmusic;
    return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }

  @override
  void dispose() {
    _text.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      if (!mounted) return;
      if (text.isEmpty) {
        toast(context, 'Nothing to paste. Copy your songs first.');
        return;
      }
      setState(() => _text.text = _text.text.trim().isEmpty ? text : '${_text.text.trimRight()}\n$text');
    } catch (_) {
      if (mounted) toast(context, 'Could not read the clipboard. Long-press the box to paste.');
    }
  }

  void _go(List<SongLine> lines) {
    final store = context.read<Store>();
    var list = _target;
    if (list == 'new') {
      final name = _name.text.trim();
      list = store.addPlaylist(name.isEmpty ? 'Imported playlist' : name).id;
    }
    final added = store.importSongs(lines, list);
    unawaited(store.fillDetails(added));
    Haptic.success();
    Navigator.of(context).pop((list, lines.length));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.read<Store>();
    final c = context.c;
    final lines = parseSongList(_text.text, searchIn: _searchIn);
    final searches = lines.where((l) => l.search).length;
    final onlyPlaylist = lines.length == 1 && lines.first.link.kind == 'playlist';
    final n = lines.length;

    Widget tip(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 18, color: c.accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: context.tt.bodySmall?.copyWith(color: c.ink.withValues(alpha: 0.8))),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: Text('Songs', style: context.tt.labelLarge?.copyWith(fontSize: 14))),
            QuietButton(label: 'Paste', icon: Icons.content_paste_rounded, onPressed: _paste),
          ],
        ),
        const SizedBox(height: 6),
        InputField(
          controller: _text,
          hint: 'Paste links or song names, one per line',
          keyboard: TextInputType.multiline,
          capitalization: TextCapitalization.none,
          maxLines: 8,
          minLines: 4,
          autofocus: widget.text.isEmpty,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        AnimatedSize(
          duration: Motion.off(context) ? Duration.zero : Motion.medium,
          curve: Motion.curve,
          alignment: Alignment.topCenter,
          child: n == 0
              ? Panel(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                  radius: 18,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text('How to bring a playlist over', style: context.tt.titleSmall),
                      ),
                      tip(
                        MusicService.spotify.icon,
                        'Spotify on a computer: open the playlist, click one song, press Ctrl+A (Cmd+A on a Mac), then Ctrl+C. Paste here.',
                      ),
                      tip(Icons.ios_share_rounded, 'Any app: tap Share on a song, then Copy link. Paste the links here, one per line.'),
                      tip(Icons.edit_note_rounded, 'Or just type the songs, one per line, like Perfect by Ed Sheeran.'),
                      tip(MusicService.youtube.icon, 'A YouTube or YouTube Music playlist link is saved whole and plays inside Ourly.'),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(n == 1 ? '1 song found' : '$n songs found', style: context.tt.titleSmall),
                    const SizedBox(height: 8),
                    Panel(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      radius: 18,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final l in lines.take(5)) _LineRow(line: l),
                          if (n > 5)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
                              child: Text('and ${n - 5} more', style: context.tt.bodySmall?.copyWith(color: c.muted)),
                            ),
                        ],
                      ),
                    ),
                    if (onlyPlaylist)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Callout(
                          icon: Icons.info_outline_rounded,
                          title: 'This is one link to a whole playlist',
                          body: lines.first.link.playsInOurly
                              ? 'Ourly saves it whole, and it plays inside Ourly.'
                              : 'Ourly saves it whole, and it opens in ${lines.first.link.service.label}. To list each song here, copy the songs themselves.',
                        ),
                      ),
                    if (searches > 0) ...[
                      FieldLabel(searches == n ? 'Open these songs in' : 'Songs without a link open in'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in MusicService.searchable)
                            Pill(label: s.label, icon: s.icon, selected: _searchIn == s, onTap: () => setState(() => _searchIn = s)),
                        ],
                      ),
                    ],
                  ],
                ),
        ),
        const FieldLabel('Put them in'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Pill(label: 'New playlist', icon: Icons.add_rounded, selected: _target == 'new', onTap: () => setState(() => _target = 'new')),
            for (final p in store.playlists)
              Pill(
                label: p.title.isEmpty ? 'Playlist' : p.title,
                icon: Icons.queue_music_rounded,
                selected: _target == p.id,
                onTap: () => setState(() => _target = p.id),
              ),
            Pill(
              label: 'Current favourites',
              icon: Icons.favorite_rounded,
              selected: _target == MusicKeys.current,
              onTap: () => setState(() => _target = MusicKeys.current),
            ),
            Pill(
              label: 'All-time favourites',
              icon: Icons.favorite_rounded,
              selected: _target == MusicKeys.alltime,
              onTap: () => setState(() => _target = MusicKeys.alltime),
            ),
          ],
        ),
        if (_target == 'new') ...[
          const SizedBox(height: 14),
          InputField(
            controller: _name,
            label: 'Playlist name',
            hint: 'Imported playlist',
            icon: Icons.queue_music_rounded,
            capitalization: TextCapitalization.words,
            maxLength: 60,
          ),
        ],
        const SizedBox(height: 20),
        PrimaryButton(
          label: n == 0 ? 'Paste songs to import' : (n == 1 ? 'Import 1 song' : 'Import $n songs'),
          icon: n == 0 ? null : Icons.playlist_add_rounded,
          onPressed: n == 0 ? null : () => _go(lines),
        ),
      ],
    );
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({required this.line});

  final SongLine line;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final link = line.link;
    final service = link.service;
    final title = line.title.isNotEmpty ? line.title : link.describe;
    final sub = [
      if (line.artist.isNotEmpty) line.artist,
      if (line.search) 'Search in ${service.label}' else if (line.title.isEmpty) 'Details fill in after import' else service.label,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          IconSquare(service.icon, color: service.color, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.tt.bodySmall?.copyWith(color: c.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
