import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:home_widget/home_widget.dart';

import '../core/config.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../ui/anim.dart';
import '../ui/art.dart';
import '../ui/style.dart';
import 'media.dart';

const _loveReceiver = 'app.dearly.dearly.widget.LoveWidgetReceiver';

const _loveStatus = {'heart': 'Heart sent', 'hug': 'Hug sent', 'kiss': 'Kiss sent', 'thinking': 'Thought sent'};

@pragma('vm:entry-point')
Future<void> loveTapped(Uri? uri) async {
  final type = uri?.queryParameters['type'] ?? '';
  final status = _loveStatus[type];
  if (status == null) return;
  try {
    final queue = WidgetBridge.decodeQueue(await HomeWidget.getWidgetData<String>(WidgetBridge.queueKey));
    queue.add({'type': type, 'at': DateTime.now().toUtc().toIso8601String()});
    await HomeWidget.saveWidgetData<String>(WidgetBridge.queueKey, jsonEncode(queue));
    final partner = await HomeWidget.getWidgetData<String>('partner') ?? '';
    await HomeWidget.saveWidgetData<String>('love_status', status);
    await HomeWidget.saveWidgetData<String>('love_note', WidgetBridge.waitingNote(partner));
    await HomeWidget.updateWidget(qualifiedAndroidName: _loveReceiver);
  } catch (e) {
    debugPrint('Love tap not saved: $e');
  }
}

class WidgetBridge {
  WidgetBridge(this.store, {this.media});

  final Store store;
  Media? media;
  Timer? _debounce;
  String? _last;
  String? _photo;
  bool _flushing = false;
  StreamSubscription<Uri?>? _clicks;

  void Function(String target)? onOpen;

  static const _mac = MethodChannel('app.dearly/widgets');

  static const queueKey = 'pending_pings';

  static const androidReceivers = [
    'app.dearly.dearly.widget.TogetherWidgetReceiver',
    'app.dearly.dearly.widget.NextDayWidgetReceiver',
    'app.dearly.dearly.widget.NoteWidgetReceiver',
    'app.dearly.dearly.widget.MoodWidgetReceiver',
    _loveReceiver,
    'app.dearly.dearly.widget.QuestionWidgetReceiver',
    'app.dearly.dearly.widget.ChatWidgetReceiver',
    'app.dearly.dearly.widget.ListenWidgetReceiver',
    'app.dearly.dearly.widget.MemoryWidgetReceiver',
  ];

  static const iosKinds = [
    'DearlyTogether',
    'DearlyNextDay',
    'DearlyNote',
    'DearlyMood',
    'DearlyLove',
    'DearlyQuestion',
    'DearlyChat',
    'DearlyListen',
    'DearlyMemory',
  ];

  static const keys = [
    'ready',
    'names',
    'partner',
    'days',
    'days_label',
    'since',
    'days_progress',
    'days_goal',
    'next_title',
    'next_when',
    'next_date',
    'next_days',
    'note',
    'note_from',
    'mood',
    'mood_id',
    'mood_line',
    'mood_when',
    'mood_color',
    'love_hint',
    'love_ready',
    'question',
    'question_state',
    'question_status',
    'chat_unread',
    'chat_from',
    'chat_last',
    'chat_when',
    'listen_title',
    'listen_artist',
    'listen_state',
    'memory_caption',
    'memory_title',
    'memory_when',
    'memory_photo_id',
    'accent',
    'accent2',
  ];

  static bool get _mobile => !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  static bool get _macos => !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  static String _hex(int argb) => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  static String waitingNote(String partner) => partner.isEmpty ? 'Sends when Ourly next syncs' : '$partner gets it when Ourly next syncs';

  static List<Map<String, dynamic>> decodeQueue(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final value = jsonDecode(raw);
      if (value is List) {
        return [
          for (final e in value)
            if (e is Map) Map<String, dynamic>.from(e),
        ];
      }
    } catch (_) {}
    return [];
  }

  static Map<String, String> snapshot(Store store) {
    final accent = accentOf(store.themeAccent);
    final out = {for (final k in keys) k: ''};
    out['accent'] = _hex(accent.primary.toARGB32());
    out['accent2'] = _hex(accent.secondary.toARGB32());
    if (!store.signedIn) {
      out['ready'] = '0';
      out['names'] = AppConfig.appName;
      out['days_label'] = 'Open Ourly to begin';
      return out;
    }
    final partner = store.partnerFirst;
    final me = store.myFirst.isEmpty ? 'Me' : store.myFirst;
    out['ready'] = '1';
    out['names'] = '$me & $partner';
    out['partner'] = partner;
    out['love_hint'] = store.solo ? 'Pair up in Ourly to send love' : 'Tap to send $partner a little love';
    out['love_ready'] = store.solo ? '0' : '1';
    _together(store, out);
    _next(store, out);
    _note(store, out);
    _mood(store, out, partner);
    _question(store, out, partner);
    _chat(store, out, partner);
    _listen(store, out, partner);
    _memory(store, out);
    return out;
  }

  static void _together(Store store, Map<String, String> out) {
    final days = store.daysTogether;
    final since = store.since;
    out['days'] = days == null ? '' : groupDigits(days);
    out['days_label'] = days == null ? 'Add your start date' : (days == 1 ? 'day together' : 'days together');
    if (since == null) return;
    out['since'] = 'Since ${longDate(since)}';
    final (progress, goal) = _anniversary(since);
    out['days_progress'] = '$progress';
    out['days_goal'] = goal;
  }

  static (int, String) _anniversary(DateTime since) {
    final now = today;
    final start = dayOf(since);
    if (start.isAfter(now)) return (0, '');
    var next = nextYearly(start, now);
    if (next.year <= start.year) next = nextYearly(start, DateTime(start.year + 1));
    final years = next.year - start.year;
    var previous = nextYearly(start, DateTime(next.year - 1));
    if (previous.isBefore(start)) previous = start;
    final total = daysBetween(previous, next);
    final done = daysBetween(previous, now);
    final left = daysBetween(now, next);
    final span = years == 1 ? 'one year' : '$years years';
    if (left <= 0) return (100, years == 1 ? 'One year today' : '$years years today');
    final progress = total <= 0 ? 0 : (done * 100 / total).round().clamp(0, 100);
    return (progress, '${left == 1 ? '1 day' : '$left days'} to $span');
  }

  static void _next(Store store, Map<String, String> out) {
    final next = store.nextDay;
    if (next == null) return;
    out['next_title'] = next.title;
    out['next_when'] = inDays(next.daysLeft);
    out['next_date'] = longDate(next.date);
    out['next_days'] = '${next.daysLeft}';
  }

  static void _note(Store store, Map<String, String> out) {
    final note = store.pinnedNote;
    if (note == null) return;
    out['note'] = note.text;
    out['note_from'] = 'From ${store.nameOf(note.author)}';
  }

  static void _mood(Store store, Map<String, String> out, String partner) {
    final mood = store.moodOf(store.partnerId);
    if (mood == null) return;
    final choice = choiceOf(moods, mood.s('mood'));
    out['mood'] = choice.label;
    out['mood_id'] = choice.id;
    out['mood_line'] = '$partner, ${choice.label.toLowerCase()}';
    out['mood_when'] = dateTimeLabel(mood.createdAt);
    out['mood_color'] = _hex(moodColor(choice.id).toARGB32());
  }

  static void _question(Store store, Map<String, String> out, String partner) {
    final day = today;
    out['question'] = store.questionFor(day);
    final mine = store.answerOf(store.me, day) != null;
    if (store.solo) {
      out['question_status'] = mine ? 'me' : 'none';
      out['question_state'] = mine ? 'You answered today' : 'Answer it in Ourly';
      return;
    }
    final theirs = store.answerOf(store.partnerId, day) != null;
    if (mine && theirs) {
      out['question_status'] = 'both';
      out['question_state'] = 'You both answered. Open Ourly to compare.';
    } else if (theirs) {
      out['question_status'] = 'partner';
      out['question_state'] = '$partner answered. Yours unlocks it.';
    } else if (mine) {
      out['question_status'] = 'me';
      out['question_state'] = 'You answered. Waiting for $partner.';
    } else {
      out['question_status'] = 'none';
      out['question_state'] = 'Answer to see what $partner says.';
    }
  }

  static void _chat(Store store, Map<String, String> out, String partner) {
    Item? last;
    var unread = 0;
    for (final m in store.all(Kind.message)) {
      if (store.isMine(m)) continue;
      if (m.data['seen'] != true) unread++;
      if (last == null || m.createdAt.isAfter(last.createdAt)) last = m;
    }
    out['chat_unread'] = '$unread';
    out['chat_from'] = partner;
    if (last == null) return;
    out['chat_last'] = _messageText(last);
    out['chat_when'] = dateTimeLabel(last.createdAt);
  }

  static String _messageText(Item m) {
    final text = m.text.trim();
    if (text.isNotEmpty) return text;
    return switch (m.type) {
      'voice' || 'audio' => 'Voice note',
      'photo' || 'image' => 'Photo',
      'doodle' || 'drawing' => 'Drawing',
      'sticker' => 'Sticker',
      _ => 'New message',
    };
  }

  static String _pick(String? first, String second) {
    final a = first?.trim() ?? '';
    return a.isNotEmpty ? a : second.trim();
  }

  static void _listen(Store store, Map<String, String> out, String partner) {
    final now = DateTime.now();
    Item? session;
    for (final l in store.all(Kind.listen)) {
      final status = l.s('status');
      if (status != 'playing' && status != 'requested') continue;
      if (now.difference(l.updatedAt) > const Duration(hours: 6)) continue;
      if (session == null || l.updatedAt.isAfter(session.updatedAt)) session = l;
    }
    if (session == null) return;
    final track = store.find(session.s('track'));
    out['listen_title'] = _pick(track?.title, session.title);
    out['listen_artist'] = _pick(track?.s('artist'), session.s('artist'));
    if (session.s('status') == 'playing') {
      out['listen_state'] = 'Listening together now';
    } else {
      out['listen_state'] = store.isMine(session) ? 'Waiting for $partner to join' : '$partner wants to listen together';
    }
  }

  static bool _onThisDay(DateTime? d, DateTime now) => d != null && d.month == now.month && d.day == now.day && d.year < now.year;

  static void _memory(Store store, Map<String, String> out) {
    final now = today;
    final all = store.moments();
    if (all.isEmpty) return;
    final hits =
        [
          for (final m in all)
            if (_onThisDay(m.t('date'), now)) m,
        ]..sort((a, b) {
          final photos = (b.photos.isNotEmpty ? 1 : 0) - (a.photos.isNotEmpty ? 1 : 0);
          return photos != 0 ? photos : a.t('date')!.compareTo(b.t('date')!);
        });
    final Item memory;
    if (hits.isNotEmpty) {
      memory = hits.first;
      final years = now.year - memory.t('date')!.year;
      out['memory_caption'] = 'On this day';
      out['memory_when'] = '$years ${years == 1 ? 'year' : 'years'} ago today';
    } else {
      final withPhotos = all.where((m) => m.photos.isNotEmpty).toList();
      final pool = withPhotos.isEmpty ? all : withPhotos;
      memory = pool[daysBetween(DateTime(2024), now).abs() % pool.length];
      out['memory_caption'] = 'A memory';
      out['memory_when'] = longDate(memory.date ?? memory.createdAt);
    }
    final title = memory.title.trim();
    out['memory_title'] = title.isEmpty ? 'A day together' : title;
    out['memory_photo_id'] = memory.photos.isEmpty ? '' : memory.photos.first;
  }

  Future<void> init() async {
    if (!_mobile && !_macos) return;
    if (_mobile) {
      try {
        await HomeWidget.setAppGroupId(AppConfig.appGroupId);
        if (defaultTargetPlatform == TargetPlatform.android) {
          await HomeWidget.registerInteractivityCallback(loveTapped);
        }
        final launch = await HomeWidget.initiallyLaunchedFromHomeWidget();
        if (launch != null) Future.delayed(const Duration(milliseconds: 700), () => _open(launch));
        _clicks = HomeWidget.widgetClicked.listen(_open);
      } catch (e) {
        debugPrint('Widgets unavailable: $e');
      }
    }
    store.addListener(_soon);
    media?.addListener(_soon);
    await push();
  }

  void _open(Uri? uri) {
    if (uri == null || uri.scheme != AppConfig.urlScheme) return;
    onOpen?.call(uri.host);
  }

  void dispose() {
    _debounce?.cancel();
    _clicks?.cancel();
    store.removeListener(_soon);
    media?.removeListener(_soon);
  }

  void _soon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), push);
  }

  Future<void> flushPending() async {
    if (!_mobile || _flushing || !store.signedIn) return;
    _flushing = true;
    try {
      final queue = decodeQueue(await HomeWidget.getWidgetData<String>(queueKey));
      if (queue.isEmpty) return;
      await HomeWidget.saveWidgetData<String>(queueKey, '[]');
      for (final entry in store.solo ? const <Map<String, dynamic>>[] : queue) {
        final type = entry['type'];
        if (type is String && _loveStatus.containsKey(type)) store.sendPing(type);
      }
      await HomeWidget.saveWidgetData<String>('love_status', '');
      await HomeWidget.saveWidgetData<String>('love_note', '');
      _last = null;
    } catch (e) {
      debugPrint('Widget queue not sent: $e');
    } finally {
      _flushing = false;
    }
  }

  Future<void> push() async {
    if (!_mobile && !_macos) return;
    await flushPending();
    final data = snapshot(store);
    final signature = jsonEncode(data);
    if (signature == _last) return;
    _last = signature;
    try {
      if (_macos) {
        await _mac.invokeMethod<void>('update', data);
        return;
      }
      for (final entry in data.entries) {
        await HomeWidget.saveWidgetData<String>(entry.key, entry.value);
      }
      await _syncPhoto(data['memory_photo_id'] ?? '');
      await _refresh();
    } catch (e) {
      debugPrint('Widget update skipped: $e');
    }
  }

  Future<void> _refresh() async {
    final android = defaultTargetPlatform == TargetPlatform.android;
    for (final name in android ? androidReceivers : iosKinds) {
      try {
        if (android) {
          await HomeWidget.updateWidget(qualifiedAndroidName: name);
        } else {
          await HomeWidget.updateWidget(iOSName: name);
        }
      } catch (e) {
        debugPrint('Widget $name not refreshed: $e');
      }
    }
  }

  Future<void> _syncPhoto(String id) async {
    if (id == _photo) return;
    final media = this.media;
    if (id.isEmpty || media == null) {
      await HomeWidget.saveWidgetData<String>('memory_photo', '');
      _photo = id;
      return;
    }
    final bytes = await media.load(id);
    final small = bytes == null ? null : await _shrink(bytes);
    if (small == null) {
      _last = null;
      return;
    }
    await HomeWidget.saveFile('memory_photo', small, extension: 'png');
    _photo = id;
  }

  static Future<Uint8List?> _shrink(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes, targetWidth: 520);
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      frame.image.dispose();
      codec.dispose();
      return data?.buffer.asUint8List();
    } catch (e) {
      debugPrint('Widget photo skipped: $e');
      return null;
    }
  }
}
