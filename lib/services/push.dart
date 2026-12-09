import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/models.dart';
import '../data/store.dart';
import 'cloud.dart';

class Push {
  Push._();

  static final Push instance = Push._();

  static const _channel = MethodChannel('app.dearly/push');

  Store? _store;
  Cloud? _cloud;
  String? token;
  String? _sent;
  bool _wired = false;
  bool _busy = false;
  bool _again = false;
  Timer? _debounce;

  void Function(String target)? onOpen;

  static bool get supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  bool get registered => token != null && token!.isNotEmpty;

  bool get live => registered && Cloud.on;

  Future<void> init(Store store, Cloud cloud) async {
    if (!supported) return;
    _store = store;
    _cloud = cloud;
    if (!_wired) {
      _wired = true;
      _channel.setMethodCallHandler(_onCall);
      store.addListener(_soon);
      cloud.addListener(_soon);
    }
    await _takeActions();
    _refreshOffset(store);
    if (_shouldAsk(store)) {
      store.setDevice('pushAsked', true);
      await requestPermission();
    }
    await refresh();
  }

  bool _shouldAsk(Store store) => store.signedIn && store.notificationsOn && store.paired && !store.solo && !store.isDemo && store.device('pushAsked') != true;

  void _refreshOffset(Store store) {
    if (!store.signedIn) return;
    final prefs = store.profile.map('push');
    if (prefs.isEmpty) return;
    final offset = DateTime.now().timeZoneOffset.inMinutes;
    if (prefs['offset'] == offset) return;
    store.update(store.profile, {
      'push': {...prefs, 'offset': offset},
    });
  }

  Future<bool> requestPermission() async {
    if (!supported) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        return await _channel.invokeMethod<bool>('requestPermission') ?? false;
      }
      final android = FlutterLocalNotificationsPlugin().resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? true;
    } catch (e) {
      debugPrint('Push permission not requested: $e');
      return false;
    }
  }

  Future<void> refresh() async {
    if (!supported) return;
    try {
      final next = await _channel.invokeMethod<String>('getToken');
      if (next != null && next.isNotEmpty) token = next;
    } catch (e) {
      debugPrint('Push token unavailable: $e');
    }
    await _sync();
  }

  Future<void> forget() async {
    final t = token;
    final user = _cloud?.user;
    _sent = null;
    if (t == null || user == null || !Cloud.on) return;
    try {
      await Supabase.instance.client.from('push_tokens').delete().eq('user_id', user.id).eq('token', t);
    } catch (e) {
      debugPrint('Push token not removed: $e');
    }
  }

  void _soon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), _sync);
  }

  Future<void> _sync() async {
    final store = _store;
    final cloud = _cloud;
    final t = token;
    if (store == null || cloud == null || t == null || t.isEmpty || !Cloud.on) return;
    final user = cloud.user;
    if (user == null || !store.signedIn) return;
    if (_busy) {
      _again = true;
      return;
    }
    final on = store.notificationsOn;
    final couple = cloud.coupleId;
    final now = DateTime.now().toUtc();
    final signature = '$t|${user.id}|$couple|$on|${now.toIso8601String().substring(0, 10)}';
    if (signature == _sent) return;
    _busy = true;
    try {
      final table = Supabase.instance.client.from('push_tokens');
      if (on) {
        await table.upsert({
          'user_id': user.id,
          'couple_id': couple,
          'token': t,
          'platform': Cloud.platform,
          'updated_at': now.toIso8601String(),
        }, onConflict: 'user_id,token');
      } else {
        await table.delete().eq('user_id', user.id).eq('token', t);
      }
      _sent = signature;
    } catch (e) {
      debugPrint('Push token not saved: $e');
    } finally {
      _busy = false;
      if (_again) {
        _again = false;
        unawaited(_sync());
      }
    }
  }

  Future<dynamic> _onCall(MethodCall call) async {
    switch (call.method) {
      case 'token':
        final next = call.arguments;
        if (next is String && next.isNotEmpty) {
          token = next;
          await _sync();
        }
      case 'actions':
        await _takeActions();
    }
    return null;
  }

  Future<void> _takeActions() async {
    final store = _store;
    if (store == null) return;
    List<dynamic>? actions;
    try {
      actions = await _channel.invokeMethod<List<dynamic>>('takeActions');
    } catch (_) {
      return;
    }
    for (final raw in actions ?? const []) {
      if (raw is! Map) continue;
      final action = '${raw['action'] ?? ''}';
      if (action == 'open') {
        final target = '${raw['target'] ?? ''}';
        Future.delayed(const Duration(milliseconds: 700), () => onOpen?.call(target.isEmpty ? 'home' : target));
        continue;
      }
      if (!store.signedIn) continue;
      if (action == 'reply') {
        final text = '${raw['text'] ?? ''}'.trim();
        if (text.isNotEmpty) store.add(Kind.message, {'text': text, 'type': 'text'});
      } else if (action == 'hug') {
        store.sendPing('hug');
      }
    }
  }
}
