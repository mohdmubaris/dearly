import 'dart:async';

import '../core/models.dart';
import '../services/links.dart';
import 'store.dart';

class MusicKeys {
  static const requested = 'requested';
  static const accepted = 'accepted';
  static const playing = 'playing';
  static const paused = 'paused';
  static const ended = 'ended';
  static const declined = 'declined';

  static const current = 'current';
  static const alltime = 'alltime';
}

MusicLink trackLink(Item track) => MusicLink(
  service: MusicService.of(track.s('service')),
  kind: track.s('kind', 'song'),
  url: track.s('url'),
  videoId: track.s('videoId'),
  listId: track.s('listId'),
  title: track.title,
);

MusicService trackService(Item track) => MusicService.of(track.s('service'));

bool watching(Item? track) => track?.s('shelf') == 'watch';

bool syncsLive(Item track) => trackLink(track).playsInOurly;

String _utc(DateTime d) => d.toUtc().toIso8601String();

extension MusicStore on Store {
  List<Item> get tracks => [
    for (final t in sorted(Kind.track))
      if (!watching(t)) t,
  ];

  List<Item> get shows => [
    for (final t in sorted(Kind.track))
      if (watching(t)) t,
  ];

  List<Item> get currentFavourites => [
    for (final t in tracks)
      if (t.strings('lists').contains(MusicKeys.current)) t,
  ];

  List<Item> get allTimeFavourites => [
    for (final t in tracks)
      if (t.strings('lists').contains(MusicKeys.alltime)) t,
  ];

  List<Item> tracksIn(String list) => switch (list) {
    MusicKeys.current => currentFavourites,
    MusicKeys.alltime => allTimeFavourites,
    'all' => tracks,
    _ => [
      for (final t in tracks)
        if (t.strings('lists').contains(list)) t,
    ],
  };

  List<Item> get playlists => sorted(Kind.playlist);

  List<Item> get savedPlaylists => [
    for (final t in tracks)
      if (t.s('kind') == 'playlist') t,
  ];

  String listName(String list) => switch (list) {
    MusicKeys.current => 'Current favourites',
    MusicKeys.alltime => 'All-time favourites',
    _ => find(list)?.title ?? 'Playlist',
  };

  Item addPlaylist(String name) => add(Kind.playlist, {'title': name.trim()});

  Item? trackByUrl(String url) {
    for (final t in tracks) {
      if (t.s('url') == url) return t;
    }
    return null;
  }

  void addToList(Item track, String list) {
    final lists = track.strings('lists');
    if (lists.contains(list)) return;
    update(track, {
      'lists': [...lists, list],
    });
  }

  void removeFromList(Item track, String list) {
    final lists = track.strings('lists');
    if (!lists.remove(list)) return;
    update(track, {'lists': lists});
  }

  List<Item> importSongs(List<SongLine> lines, String list) {
    final added = <Item>[];
    for (final line in lines) {
      final existing = trackByUrl(line.link.url);
      if (existing != null) {
        addToList(existing, list);
        continue;
      }
      final title = line.title.isNotEmpty ? line.title : line.link.describe;
      final item = add(Kind.track, {
        'url': line.link.url,
        'service': line.link.service.id,
        'kind': line.link.kind,
        'title': title,
        'artist': line.artist,
        'image': line.link.thumbnail,
        'videoId': line.link.videoId,
        'listId': line.link.listId,
        'lists': [list],
        'note': '',
        if (line.title.isEmpty) 'auto': true,
      });
      added.add(item);
    }
    return added;
  }

  Future<void> fillDetails(List<Item> items) async {
    final queue = [
      for (final t in items)
        if (t.data['auto'] == true && trackService(t).fetches) t,
    ];
    Future<void> worker() async {
      while (queue.isNotEmpty) {
        final t = queue.removeAt(0);
        final info = await fetchInfo(trackLink(t));
        final fresh = find(t.id);
        if (fresh == null || fresh.data['auto'] != true) continue;
        update(fresh, {
          if (info != null && info.title.isNotEmpty) 'title': info.title,
          if (info != null && info.artist.isNotEmpty) 'artist': info.artist,
          if (info != null && info.image.isNotEmpty) 'image': info.image,
          'auto': null,
        });
      }
    }

    await Future.wait([for (var i = 0; i < 3; i++) worker()]);
  }

  bool inList(Item track, String list) => track.strings('lists').contains(list);

  void toggleList(Item track, String list) {
    final lists = track.strings('lists');
    if (lists.contains(list)) {
      lists.remove(list);
    } else {
      lists.add(list);
    }
    update(track, {'lists': lists});
  }

  Item addTrack(
    MusicLink link, {
    required String title,
    String artist = '',
    String image = '',
    List<String> lists = const [],
    String note = '',
    bool watch = false,
  }) {
    return add(Kind.track, {
      if (watch) 'shelf': 'watch',
      'url': link.url,
      'service': link.service.id,
      'kind': link.kind,
      'title': title,
      'artist': artist,
      'image': image,
      'videoId': link.videoId,
      'listId': link.listId,
      'lists': [...lists],
      'note': note,
    });
  }

  Item? trackOf(Item? listen) => listen == null ? null : find(listen.s('track'));

  Item? get activeListen {
    final cutoff = DateTime.now().subtract(const Duration(hours: 12));
    Item? best;
    for (final l in all(Kind.listen)) {
      final status = l.s('status');
      if (status == MusicKeys.ended || status == MusicKeys.declined) continue;
      if (l.updatedAt.isBefore(cutoff)) continue;
      if (find(l.s('track')) == null) continue;
      if (best == null || l.createdAt.isAfter(best.createdAt)) best = l;
    }
    return best;
  }

  Item? get pendingRequestForMe {
    final l = activeListen;
    if (l == null || l.s('status') != MusicKeys.requested || l.s('by') == me) return null;
    return l;
  }

  Item? get myOpenRequest {
    final l = activeListen;
    if (l == null || l.s('status') != MusicKeys.requested || l.s('by') != me) return null;
    return l;
  }

  Item? get recentDecline {
    final cutoff = DateTime.now().subtract(const Duration(minutes: 5));
    Item? best;
    for (final l in all(Kind.listen)) {
      if (l.s('status') != MusicKeys.declined || l.s('by') != me || l.updatedAt.isBefore(cutoff)) continue;
      if (best == null || l.updatedAt.isAfter(best.updatedAt)) best = l;
    }
    return best;
  }

  bool get listeningLive {
    final status = activeListen?.s('status');
    return status == MusicKeys.playing || status == MusicKeys.paused || status == MusicKeys.accepted;
  }

  double listenPosition(Item listen, [DateTime? at]) {
    final base = listen.n('position') ?? 0;
    if (listen.s('status') != MusicKeys.playing) return base;
    final start = listen.t('startAt');
    if (start == null) return base;
    final passed = (at ?? DateTime.now()).difference(start).inMilliseconds / 1000;
    return passed <= 0 ? base : base + passed;
  }

  Item requestListen(Item track) {
    for (final l in all(Kind.listen).toList()) {
      final status = l.s('status');
      if (status != MusicKeys.ended && status != MusicKeys.declined) update(l, {'status': MusicKeys.ended});
    }
    final item = add(Kind.listen, {'track': track.id, 'status': MusicKeys.requested, 'position': 0.0, 'by': me});
    if (isDemo) {
      Timer(const Duration(seconds: 4), () {
        final fresh = find(item.id);
        if (fresh != null && fresh.s('status') == MusicKeys.requested) acceptListen(fresh, as: partnerId);
      });
    }
    return item;
  }

  void acceptListen(Item item, {String? as}) {
    final who = as ?? me;
    final track = trackOf(item);
    if (track != null && watching(track) && !syncsLive(track)) {
      update(item, {
        'status': MusicKeys.paused,
        'ready': true,
        'readyBy': [who],
        'position': item.n('position') ?? 0.0,
        'actor': who,
      });
      return;
    }
    update(item, {
      'status': MusicKeys.playing,
      'startAt': _utc(DateTime.now().add(const Duration(seconds: 5))),
      'position': item.n('position') ?? 0.0,
      'actor': who,
    });
  }

  bool isReady(Item listen, String who) => listen.strings('readyBy').contains(who);

  void markReady(Item listen, bool ready) {
    final list = listen.strings('readyBy')..remove(me);
    if (ready) list.add(me);
    update(listen, {'readyBy': list});
  }

  void declineListen(Item item) => update(item, {'status': MusicKeys.declined});

  void pauseListen(double position, [Item? item]) {
    final l = item ?? activeListen;
    if (l == null) return;
    update(l, {'status': MusicKeys.paused, 'position': position < 0 ? 0.0 : position, 'actor': me, 'readyBy': <String>[]});
  }

  void resumeListen(double position, [Item? item, Duration lead = const Duration(seconds: 2)]) {
    final l = item ?? activeListen;
    if (l == null) return;
    update(l, {'status': MusicKeys.playing, 'position': position < 0 ? 0.0 : position, 'startAt': _utc(DateTime.now().add(lead)), 'ready': null, 'actor': me});
  }

  void seekListen(double position, [Item? item]) {
    final l = item ?? activeListen;
    if (l == null) return;
    final at = position < 0 ? 0.0 : position;
    if (l.s('status') == MusicKeys.playing) {
      update(l, {'position': at, 'startAt': _utc(DateTime.now()), 'actor': me});
    } else {
      update(l, {'position': at, 'actor': me});
    }
  }

  void restartListen([Item? item]) {
    final l = item ?? activeListen;
    if (l == null) return;
    update(l, {'status': MusicKeys.playing, 'position': 0.0, 'startAt': _utc(DateTime.now().add(const Duration(seconds: 5))), 'actor': me});
  }

  void endListen([Item? item]) {
    final l = item ?? activeListen;
    if (l == null) return;
    update(l, {'status': MusicKeys.ended});
  }
}

void seedMusic(Store store) {
  final now = DateTime.now();
  const p = Store.placeholderPartner;
  DateTime ago(int days, [int hour = 20]) => DateTime(now.year, now.month, now.day - days, hour);

  Item track(
    String url, {
    required String title,
    required String artist,
    List<String> lists = const [],
    String note = '',
    String? author,
    required DateTime at,
  }) {
    final link = parseLink(url);
    return store.add(
      Kind.track,
      {
        'url': link.url,
        'service': link.service.id,
        'kind': link.kind,
        'title': title,
        'artist': artist,
        'image': link.thumbnail,
        'videoId': link.videoId,
        'listId': link.listId,
        'lists': lists,
        'note': note,
      },
      author: author,
      at: at,
    );
  }

  final road = store.add(Kind.playlist, {'title': 'Road trip'}, at: ago(70)).id;
  final kitchen = store.add(Kind.playlist, {'title': 'Kitchen dances'}, author: p, at: ago(30)).id;

  track(
    'https://music.apple.com/gb/album/21/420075073',
    title: '21',
    artist: 'Adele',
    lists: [MusicKeys.alltime],
    note: 'Sunday cleaning album',
    author: p,
    at: ago(240),
  );
  track(
    'https://music.apple.com/gb/album/yellow/1122782080?i=1122782283',
    title: 'Yellow',
    artist: 'Coldplay',
    lists: [MusicKeys.alltime, road],
    note: 'The first song we both knew every word of',
    at: ago(190),
  );
  track('https://www.youtube.com/watch?v=lp-EO5I60KA', title: 'Thinking Out Loud', artist: 'Ed Sheeran', lists: [MusicKeys.alltime, kitchen], at: ago(120));
  track(
    'https://open.spotify.com/album/4yP0hdKOZPNshxUOjY0cZj',
    title: 'After Hours',
    artist: 'The Weeknd',
    lists: [road],
    note: 'For long drives',
    author: p,
    at: ago(64),
  );
  track(
    'https://open.spotify.com/playlist/37i9dQZF1DX0SM0LYsmbMT',
    title: 'Jazz Vibes',
    artist: 'Spotify',
    lists: [MusicKeys.current],
    note: 'Late night jazz for working on the same call',
    at: ago(21),
  );
  track('https://www.youtube.com/watch?v=450p7goxZqg', title: 'All of Me', artist: 'John Legend', lists: [MusicKeys.current], author: p, at: ago(9));
  track(
    'https://open.spotify.com/track/0tgVpDi06FyKpA1z0VMD4v',
    title: 'Perfect',
    artist: 'Ed Sheeran',
    lists: [MusicKeys.current, MusicKeys.alltime, kitchen],
    note: 'The kitchen dance song',
    at: ago(4),
  );
  final hozier = track(
    'https://music.youtube.com/watch?v=PVjiKRfKpPI',
    title: 'Take Me to Church',
    artist: 'Hozier',
    lists: [MusicKeys.current, MusicKeys.alltime, road],
    note: 'Anything by Hozier',
    author: p,
    at: ago(1),
  );

  final golden = parseSongList('Golden Hour by JVKE', searchIn: MusicService.spotify);
  for (final line in golden) {
    store.add(Kind.track, {
      'url': line.link.url,
      'service': line.link.service.id,
      'kind': line.link.kind,
      'title': line.title,
      'artist': line.artist,
      'image': '',
      'videoId': '',
      'listId': '',
      'lists': [road],
      'note': '',
    }, at: ago(2));
  }

  Item show(String url, String title, {String note = '', String? author, required DateTime at}) {
    final link = parseLink(url);
    return store.add(
      Kind.track,
      {
        'shelf': 'watch',
        'url': link.url,
        'service': link.service.id,
        'kind': link.kind,
        'title': title,
        'artist': '',
        'image': link.wideThumbnail,
        'videoId': link.videoId,
        'listId': link.listId,
        'lists': <String>[],
        'note': note,
      },
      author: author,
      at: at,
    );
  }

  show('https://tv.apple.com/us/show/ted-lasso/umc.cmc.vtoh0mn0xn7t3c643xqonfzy', 'Ted Lasso', note: 'Season 3, episode 2', author: p, at: ago(12));
  show('https://www.netflix.com/title/80057281', 'Stranger Things', note: 'Our Friday night show. Up to season 4, episode 3', at: ago(6));
  show('https://www.youtube.com/watch?v=aqz-KE-bpKQ', 'Big Buck Bunny', note: 'Short film for a quick date night', author: p, at: ago(3));

  store.add(
    Kind.listen,
    {'track': hozier.id, 'status': MusicKeys.requested, 'position': 0.0, 'by': p},
    author: p,
    at: now.subtract(const Duration(minutes: 6)),
  );
}
