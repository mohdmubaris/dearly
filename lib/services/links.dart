import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

enum MusicService {
  spotify('Spotify', Color(0xFF1DB954), Color(0xFF12873D), Icons.graphic_eq_rounded),
  apple('Apple Music', Color(0xFFFA2D55), Color(0xFFD01842), Icons.music_note_rounded),
  ytmusic('YouTube Music', Color(0xFFE62117), Color(0xFFC0150D), Icons.album_rounded),
  youtube('YouTube', Color(0xFFFF0000), Color(0xFFCC0000), Icons.smart_display_rounded),
  soundcloud('SoundCloud', Color(0xFFFF5500), Color(0xFFC44200), Icons.cloud_rounded),
  deezer('Deezer', Color(0xFFA238FF), Color(0xFF7A1FD0), Icons.equalizer_rounded),
  tidal('Tidal', Color(0xFF52606D), Color(0xFF323C46), Icons.waves_rounded),
  amazon('Amazon Music', Color(0xFF1AA7B5), Color(0xFF0D7F8A), Icons.library_music_rounded),
  netflix('Netflix', Color(0xFFE50914), Color(0xFFB20710), Icons.movie_rounded),
  prime('Prime Video', Color(0xFF00A8E1), Color(0xFF0079A3), Icons.live_tv_rounded),
  disney('Disney+', Color(0xFF1A3FC4), Color(0xFF0E2A8F), Icons.auto_awesome_rounded),
  appletv('Apple TV', Color(0xFF5C5C66), Color(0xFF3A3A40), Icons.tv_rounded),
  max('Max', Color(0xFF2045E8), Color(0xFF1330B0), Icons.theaters_rounded),
  hulu('Hulu', Color(0xFF1CB866), Color(0xFF128A4A), Icons.connected_tv_rounded),
  hotstar('JioHotstar', Color(0xFF1F6FE0), Color(0xFF1552AA), Icons.star_rounded),
  shahid('Shahid', Color(0xFF13A86B), Color(0xFF0C7A4D), Icons.ondemand_video_rounded),
  crunchyroll('Crunchyroll', Color(0xFFF47521), Color(0xFFC4561A), Icons.animation_rounded),
  vimeo('Vimeo', Color(0xFF1AB7EA), Color(0xFF1190B8), Icons.videocam_rounded),
  twitch('Twitch', Color(0xFF9146FF), Color(0xFF6B2FD1), Icons.sports_esports_rounded),
  other('Link', Color(0xFF8C7F9E), Color(0xFF6A5E7C), Icons.link_rounded);

  const MusicService(this.label, this.color, this.deep, this.icon);

  final String label;
  final Color color;
  final Color deep;
  final IconData icon;

  String get id => name;

  bool get playsInOurly => this == youtube || this == ytmusic;

  bool get known => this != other;

  bool get fetches => this == spotify || this == youtube || this == ytmusic || this == soundcloud || this == vimeo;

  bool get video => streaming || this == youtube || this == vimeo || this == twitch;

  bool get streaming => const {netflix, prime, disney, appletv, max, hulu, hotstar, shahid, crunchyroll}.contains(this);

  static const watchable = [youtube, netflix, prime, disney, appletv, max, shahid, hotstar];

  static const searchable = [spotify, apple, ytmusic, youtube];

  static MusicService of(String id) => values.firstWhere((s) => s.name == id, orElse: () => other);
}

String musicKindLabel(String kind) => switch (kind) {
  'album' => 'Album',
  'playlist' => 'Playlist',
  'video' => 'Video',
  'show' => 'Show',
  'live' => 'Live',
  'search' => 'Search',
  _ => 'Song',
};

class MusicLink {
  const MusicLink({required this.service, required this.kind, required this.url, this.videoId = '', this.listId = '', this.title = ''});

  static const none = MusicLink(service: MusicService.other, kind: 'song', url: '');

  final MusicService service;
  final String kind;
  final String url;
  final String videoId;
  final String listId;
  final String title;

  bool get valid => url.isNotEmpty;

  bool get known => valid && service.known;

  bool get playsInOurly => service.playsInOurly && (videoId.isNotEmpty || listId.isNotEmpty);

  bool get search => kind == 'search';

  String get thumbnail => videoId.isEmpty ? '' : 'https://i.ytimg.com/vi/$videoId/mqdefault.jpg';

  String get wideThumbnail => videoId.isEmpty ? '' : 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg';

  String get youtubeUrl {
    if (videoId.isNotEmpty) {
      return 'https://www.youtube.com/watch?v=$videoId${listId.isEmpty ? '' : '&list=$listId'}';
    }
    if (listId.isNotEmpty) return 'https://www.youtube.com/playlist?list=$listId';
    return '';
  }

  String get describe => !service.known ? 'Link' : (search ? '${service.label} search' : '${service.label} ${musicKindLabel(kind).toLowerCase()}');
}

class LinkInfo {
  const LinkInfo({this.title = '', this.artist = '', this.image = ''});

  final String title;
  final String artist;
  final String image;

  bool get isEmpty => title.isEmpty && artist.isEmpty && image.isEmpty;
}

final _idPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

String? _extract(String input) {
  final text = input.trim();
  if (text.isEmpty) return null;
  final found = RegExp(r'''(https?://[^\s<>"']+)|(spotify:[A-Za-z0-9:]+)''', caseSensitive: false).firstMatch(text);
  if (found != null) return found.group(0)!.replaceFirst(RegExp(r'[.,;:!?)\]]+$'), '');
  final bare = RegExp(
    r'^((www\.|m\.)?(open\.spotify\.com|music\.apple\.com|music\.youtube\.com|youtube\.com|youtu\.be|soundcloud\.com|deezer\.com|tidal\.com|listen\.tidal\.com|music\.amazon\.[a-z.]+)/\S+)',
    caseSensitive: false,
  ).firstMatch(text);
  return bare == null ? null : 'https://${bare.group(1)}';
}

String _fromSlug(String slug) {
  if (slug.isEmpty || slug.startsWith('pl.')) return '';
  var text = slug;
  try {
    text = Uri.decodeComponent(slug);
  } catch (_) {}
  final words = text.replaceAll(RegExp(r'[-_]+'), ' ').trim().split(RegExp(r'\s+'));
  return words.where((w) => w.isNotEmpty).map((w) => w.characters.first.toUpperCase() + w.characters.skip(1).toString()).join(' ');
}

String _cleanList(String? list) {
  if (list == null || list.isEmpty || list.startsWith('RD')) return '';
  return list;
}

MusicLink parseLink(String input) {
  final raw = _extract(input);
  if (raw == null) return MusicLink.none;
  if (raw.toLowerCase().startsWith('spotify:')) return _spotifyUri(raw);
  final uri = Uri.tryParse(raw);
  if (uri == null || uri.host.isEmpty || !(uri.scheme == 'https' || uri.scheme == 'http')) return MusicLink.none;
  final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (host == 'open.spotify.com' || host == 'play.spotify.com') return _spotify(segments, raw);
  if (host == 'spotify.link' || host == 'spotify.app.link') {
    return MusicLink(service: MusicService.spotify, kind: 'song', url: raw);
  }
  if (host.endsWith('music.apple.com') || host == 'itunes.apple.com') return _apple(uri, segments);
  if (host == 'music.youtube.com') return _ytmusic(uri, segments, raw);
  if (host == 'youtube.com' || host == 'm.youtube.com' || host == 'youtu.be' || host == 'youtube-nocookie.com') {
    return _youtube(uri, host, segments, raw);
  }
  if (host == 'soundcloud.com' || host == 'm.soundcloud.com' || host == 'on.soundcloud.com') return _soundcloud(host, segments);
  if (host == 'deezer.com' || host.endsWith('.deezer.com') || host == 'deezer.page.link') {
    return _byPath(MusicService.deezer, segments, 'https://www.deezer.com/${segments.join('/')}', _deezerKinds);
  }
  if (host == 'tidal.com' || host.endsWith('.tidal.com')) {
    return _byPath(MusicService.tidal, segments, 'https://tidal.com/${segments.join('/')}', _tidalKinds);
  }
  if (host.startsWith('music.amazon.') || (host == 'amazon.com' && segments.contains('music'))) return _amazon(uri, segments);
  final watch = _watchService(host, segments);
  if (watch != null) {
    final url = Uri(scheme: 'https', host: uri.host, pathSegments: segments, query: _keepQuery(watch, uri)).toString();
    final kind = switch (watch) {
      MusicService.vimeo => 'video',
      MusicService.twitch => segments.contains('videos') || host == 'clips.twitch.tv' ? 'video' : 'live',
      _ => 'show',
    };
    return MusicLink(service: watch, kind: kind, url: url, title: _showTitle(watch, segments));
  }
  return MusicLink(service: MusicService.other, kind: 'song', url: uri.toString());
}

bool _on(String host, String domain) => host == domain || host.endsWith('.$domain');

MusicService? _watchService(String host, List<String> segments) {
  if (_on(host, 'netflix.com')) return MusicService.netflix;
  if (_on(host, 'primevideo.com') || (host.startsWith('amazon.') && segments.join('/').contains('gp/video'))) return MusicService.prime;
  if (_on(host, 'disneyplus.com')) return MusicService.disney;
  if (host == 'tv.apple.com') return MusicService.appletv;
  if (_on(host, 'max.com') || _on(host, 'hbomax.com')) return MusicService.max;
  if (_on(host, 'hulu.com')) return MusicService.hulu;
  if (_on(host, 'hotstar.com') || _on(host, 'jiocinema.com')) return MusicService.hotstar;
  if (_on(host, 'shahid.mbc.net') || _on(host, 'shahid.net')) return MusicService.shahid;
  if (_on(host, 'crunchyroll.com')) return MusicService.crunchyroll;
  if (_on(host, 'vimeo.com')) return MusicService.vimeo;
  if (_on(host, 'twitch.tv')) return MusicService.twitch;
  return null;
}

String? _keepQuery(MusicService service, Uri uri) {
  if (service == MusicService.netflix) {
    final id = uri.queryParameters['jbv'] ?? '';
    return id.isEmpty ? null : 'jbv=$id';
  }
  return uri.query.isEmpty || service == MusicService.vimeo || service == MusicService.twitch ? null : uri.query;
}

final _uuidTail = RegExp(r'-?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', caseSensitive: false);

String _showTitle(MusicService service, List<String> segments) {
  if (service == MusicService.vimeo || service == MusicService.twitch || service == MusicService.netflix) return '';
  var best = '';
  for (final raw in segments) {
    final seg = raw.replaceFirst(_uuidTail, '');
    if (!seg.contains('-') || !RegExp('[a-zA-Z]{3}').hasMatch(seg)) continue;
    if (RegExp(r'^[A-Z0-9]{8,}$').hasMatch(seg) || seg.startsWith('umc.')) continue;
    if (seg.length > best.length) best = seg;
  }
  return _fromSlug(best);
}

const _deezerKinds = {'track': 'song', 'album': 'album', 'playlist': 'playlist', 'artist': 'playlist', 'episode': 'song', 'show': 'playlist'};

const _tidalKinds = {'track': 'song', 'album': 'album', 'playlist': 'playlist', 'mix': 'playlist', 'artist': 'playlist', 'video': 'video'};

MusicLink _byPath(MusicService service, List<String> segments, String url, Map<String, String> kinds) {
  for (final segment in segments) {
    final kind = kinds[segment];
    if (kind != null) return MusicLink(service: service, kind: kind, url: url);
  }
  return MusicLink(service: service, kind: 'song', url: url);
}

MusicLink _soundcloud(String host, List<String> segments) {
  final url = 'https://${host == 'on.soundcloud.com' ? host : 'soundcloud.com'}/${segments.join('/')}';
  if (host == 'on.soundcloud.com') return MusicLink(service: MusicService.soundcloud, kind: 'song', url: url);
  final kind = segments.length == 1 || segments.contains('sets') ? 'playlist' : 'song';
  return MusicLink(service: MusicService.soundcloud, kind: kind, url: url);
}

MusicLink _amazon(Uri uri, List<String> segments) {
  final track = uri.queryParameters['trackAsin'] ?? '';
  final url = Uri(scheme: 'https', host: uri.host, pathSegments: segments, queryParameters: track.isEmpty ? null : {'trackAsin': track}).toString();
  final first = segments.isEmpty ? '' : segments.first;
  final kind = switch (first) {
    'playlists' || 'user-playlists' || 'artists' || 'stations' => 'playlist',
    'albums' => track.isEmpty ? 'album' : 'song',
    _ => 'song',
  };
  return MusicLink(service: MusicService.amazon, kind: kind, url: url);
}

String searchUrl(MusicService service, String query) {
  final q = query.trim();
  return switch (service) {
    MusicService.spotify => 'https://open.spotify.com/search/${Uri.encodeComponent(q)}',
    MusicService.apple => 'https://music.apple.com/search?term=${Uri.encodeQueryComponent(q)}',
    MusicService.youtube => 'https://www.youtube.com/results?search_query=${Uri.encodeQueryComponent(q)}',
    _ => 'https://music.youtube.com/search?q=${Uri.encodeQueryComponent(q)}',
  };
}

class SongLine {
  const SongLine({required this.link, this.title = '', this.artist = ''});

  final MusicLink link;
  final String title;
  final String artist;

  bool get search => link.search;
}

final _linkPattern = RegExp(r'''(https?://[^\s<>"']+)|(spotify:[A-Za-z]+:[A-Za-z0-9]+)''', caseSensitive: false);
final _timePattern = RegExp(r'^\d{1,2}(:\d{2}){1,2}$');

(String, String) _titleArtist(String line) {
  final tabs = line.split('\t').map((f) => f.trim()).where((f) => f.isNotEmpty && !_timePattern.hasMatch(f)).toList();
  if (tabs.length > 1) return (tabs[0], tabs[1]);
  final by = RegExp(r'^(.+?)\s+by\s+(.+)$', caseSensitive: false).firstMatch(line);
  if (by != null) return (by.group(1)!.trim(), by.group(2)!.trim());
  final dash = RegExp(r'^(.+?)\s+[-\u2013\u2014]\s+(.+)$').firstMatch(line);
  if (dash != null) return (dash.group(1)!.trim(), dash.group(2)!.trim());
  return (line, '');
}

List<SongLine> parseSongList(String text, {MusicService searchIn = MusicService.ytmusic, int limit = 300}) {
  final found = <SongLine>[];
  final seen = <String>{};
  void keep(SongLine line) {
    if (found.length >= limit || !line.link.valid || !seen.add(line.link.url)) return;
    found.add(line);
  }

  for (final raw in text.split(RegExp(r'\r?\n'))) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final links = _linkPattern.allMatches(line).map((m) => m.group(0)!).toList();
    if (links.isNotEmpty) {
      for (final l in links) {
        final link = parseLink(l);
        keep(SongLine(link: link, title: link.title));
      }
      continue;
    }
    final bare = parseLink(line);
    if (bare.valid) {
      keep(SongLine(link: bare, title: bare.title));
      continue;
    }
    final cleaned = line.replaceFirst(RegExp(r'^(\d+[.)]\s+|[-*\u2022]\s+)'), '').trim();
    if (cleaned.length < 2 || cleaned.length > 160) continue;
    final (title, artist) = _titleArtist(cleaned);
    final query = [title, artist].where((s) => s.isNotEmpty).join(' ');
    keep(
      SongLine(
        link: MusicLink(service: searchIn, kind: 'search', url: searchUrl(searchIn, query)),
        title: title,
        artist: artist,
      ),
    );
  }
  return found;
}

const _spotifyKinds = {'track': 'song', 'episode': 'song', 'album': 'album', 'playlist': 'playlist', 'artist': 'playlist', 'show': 'playlist'};

MusicLink _spotify(List<String> segments, String raw) {
  for (var i = 0; i < segments.length - 1; i++) {
    final kind = _spotifyKinds[segments[i]];
    if (kind == null) continue;
    final id = segments[i + 1];
    return MusicLink(service: MusicService.spotify, kind: kind, url: 'https://open.spotify.com/${segments[i]}/$id');
  }
  return MusicLink(service: MusicService.spotify, kind: 'song', url: raw);
}

MusicLink _spotifyUri(String raw) {
  final parts = raw.split(':');
  for (var i = 1; i < parts.length - 1; i++) {
    final kind = _spotifyKinds[parts[i]];
    if (kind == null) continue;
    return MusicLink(service: MusicService.spotify, kind: kind, url: 'https://open.spotify.com/${parts[i]}/${parts[i + 1]}');
  }
  return MusicLink.none;
}

const _appleKinds = {'song': 'song', 'album': 'album', 'playlist': 'playlist', 'music-video': 'video', 'artist': 'playlist', 'station': 'playlist'};

MusicLink _apple(Uri uri, List<String> segments) {
  final song = uri.queryParameters['i'] ?? '';
  var at = -1;
  for (var i = 0; i < segments.length; i++) {
    if (_appleKinds.containsKey(segments[i])) {
      at = i;
      break;
    }
  }
  final kind = song.isNotEmpty ? 'song' : (at < 0 ? 'song' : _appleKinds[segments[at]]!);
  final slug = at >= 0 && segments.length > at + 2 ? segments[at + 1] : '';
  final url = Uri(scheme: 'https', host: 'music.apple.com', pathSegments: segments, queryParameters: song.isEmpty ? null : {'i': song}).toString();
  return MusicLink(service: MusicService.apple, kind: kind, url: url, title: _fromSlug(slug));
}

MusicLink _ytmusic(Uri uri, List<String> segments, String raw) {
  final first = segments.isEmpty ? '' : segments.first;
  final video = uri.queryParameters['v'] ?? '';
  final list = _cleanList(uri.queryParameters['list']);
  if (first == 'watch' && _idPattern.hasMatch(video)) {
    return MusicLink(
      service: MusicService.ytmusic,
      kind: 'song',
      url: 'https://music.youtube.com/watch?v=$video${list.isEmpty ? '' : '&list=$list'}',
      videoId: video,
      listId: list,
    );
  }
  if (first == 'playlist' && list.isNotEmpty) {
    return MusicLink(
      service: MusicService.ytmusic,
      kind: list.startsWith('OLAK5uy_') ? 'album' : 'playlist',
      url: 'https://music.youtube.com/playlist?list=$list',
      listId: list,
    );
  }
  if (first == 'browse') return MusicLink(service: MusicService.ytmusic, kind: 'album', url: raw);
  return MusicLink(service: MusicService.ytmusic, kind: 'song', url: raw);
}

MusicLink _youtube(Uri uri, String host, List<String> segments, String raw) {
  final list = _cleanList(uri.queryParameters['list']);
  var video = '';
  if (host == 'youtu.be') {
    video = segments.isEmpty ? '' : segments.first;
  } else if (segments.isNotEmpty && segments.first == 'watch') {
    video = uri.queryParameters['v'] ?? '';
  } else if (segments.length > 1 && const {'shorts', 'embed', 'live', 'v'}.contains(segments.first)) {
    video = segments[1];
  }
  if (_idPattern.hasMatch(video)) {
    return MusicLink(
      service: MusicService.youtube,
      kind: 'video',
      url: 'https://www.youtube.com/watch?v=$video${list.isEmpty ? '' : '&list=$list'}',
      videoId: video,
      listId: list,
    );
  }
  if (list.isNotEmpty) {
    return MusicLink(service: MusicService.youtube, kind: 'playlist', url: 'https://www.youtube.com/playlist?list=$list', listId: list);
  }
  return MusicLink(service: MusicService.youtube, kind: 'video', url: raw);
}

String _loose(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

LinkInfo _youtubeInfo(Map<String, dynamic> j, MusicLink link) {
  var title = (j['title'] as String? ?? '').trim();
  var author = (j['author_name'] as String? ?? '').trim();
  author = author.replaceFirst(RegExp(r'\s*-\s*Topic$'), '').replaceFirst(RegExp(r'VEVO$'), '').trim();
  title = title
      .replaceAll(RegExp(r'\s*[\(\[][^\)\]]*(official|lyric|audio|video|visuali[sz]er|hd|4k|remaster)[^\)\]]*[\)\]]', caseSensitive: false), '')
      .trim();
  final dash = title.indexOf(' - ');
  if (dash > 0) {
    final left = title.substring(0, dash).trim();
    final right = title.substring(dash + 3).trim();
    final a = _loose(author);
    final l = _loose(left);
    if (right.isNotEmpty && (a.isEmpty || l.contains(a) || a.contains(l))) {
      author = left;
      title = right;
    }
  }
  var image = j['thumbnail_url'] as String? ?? '';
  if (link.thumbnail.isNotEmpty) image = link.thumbnail;
  return LinkInfo(title: title, artist: author, image: image);
}

Future<LinkInfo?> fetchInfo(MusicLink link) async {
  if (!link.valid) return null;
  try {
    switch (link.service) {
      case MusicService.youtube || MusicService.ytmusic:
        final target = link.youtubeUrl;
        if (target.isEmpty) return null;
        final res = await http.get(Uri.https('www.youtube.com', '/oembed', {'url': target, 'format': 'json'})).timeout(const Duration(seconds: 6));
        if (res.statusCode != 200) return null;
        final info = _youtubeInfo(Map<String, dynamic>.from(jsonDecode(res.body) as Map), link);
        return info.isEmpty ? null : info;
      case MusicService.spotify:
        final res = await http.get(Uri.https('open.spotify.com', '/oembed', {'url': link.url})).timeout(const Duration(seconds: 6));
        if (res.statusCode != 200) return null;
        final j = Map<String, dynamic>.from(jsonDecode(res.body) as Map);
        final info = LinkInfo(
          title: (j['title'] as String? ?? '').trim(),
          artist: (j['author_name'] as String? ?? '').trim(),
          image: j['thumbnail_url'] as String? ?? '',
        );
        return info.isEmpty ? null : info;
      case MusicService.soundcloud:
        final res = await http.get(Uri.https('soundcloud.com', '/oembed', {'url': link.url, 'format': 'json'})).timeout(const Duration(seconds: 6));
        if (res.statusCode != 200) return null;
        final j = Map<String, dynamic>.from(jsonDecode(res.body) as Map);
        final artist = (j['author_name'] as String? ?? '').trim();
        var title = (j['title'] as String? ?? '').trim();
        if (artist.isNotEmpty && title.toLowerCase().endsWith(' by ${artist.toLowerCase()}')) {
          title = title.substring(0, title.length - artist.length - 4).trim();
        }
        final info = LinkInfo(title: title, artist: artist, image: j['thumbnail_url'] as String? ?? '');
        return info.isEmpty ? null : info;
      case MusicService.vimeo:
        final res = await http.get(Uri.https('vimeo.com', '/api/oembed.json', {'url': link.url})).timeout(const Duration(seconds: 6));
        if (res.statusCode != 200) return null;
        final j = Map<String, dynamic>.from(jsonDecode(res.body) as Map);
        final info = LinkInfo(
          title: (j['title'] as String? ?? '').trim(),
          artist: (j['author_name'] as String? ?? '').trim(),
          image: j['thumbnail_url'] as String? ?? '',
        );
        return info.isEmpty ? null : info;
      case MusicService.apple ||
          MusicService.deezer ||
          MusicService.tidal ||
          MusicService.amazon ||
          MusicService.netflix ||
          MusicService.prime ||
          MusicService.disney ||
          MusicService.appletv ||
          MusicService.max ||
          MusicService.hulu ||
          MusicService.hotstar ||
          MusicService.shahid ||
          MusicService.crunchyroll ||
          MusicService.twitch:
        return link.title.isEmpty ? null : LinkInfo(title: link.title);
      case MusicService.other:
        return null;
    }
  } catch (_) {
    return null;
  }
}

bool get inAppPlayback =>
    kIsWeb || defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS;

bool playsHere(MusicLink link) => inAppPlayback && link.playsInOurly;

Future<bool> openMusicLink(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || url.isEmpty) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
