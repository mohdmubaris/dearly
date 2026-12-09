import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/store.dart';

int notificationIdFor(String key) {
  var h = 0x811c9dc5;
  for (final c in key.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0x7fffffff;
  }
  return h;
}

class Notifications {
  Notifications(this.store);

  final Store store;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  Timer? _debounce;

  void Function(String key)? onOpen;

  List<Alert> Function()? extraAlerts;

  bool get supported => !kIsWeb;

  bool get remindersOn => store.profile.map('push')['reminders'] != false;

  Future<void> init() async {
    if (kIsWeb) return;
    try {
      tzdata.initializeTimeZones();
      try {
        final info = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(info.identifier));
      } catch (_) {
        tz.setLocalLocation(tz.UTC);
      }
      const darwin = DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false);
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_dearly'),
          iOS: darwin,
          macOS: darwin,
          windows: WindowsInitializationSettings(appName: 'Ourly', appUserModelId: 'Dearly.Dearly.Desktop', guid: 'b7a4d9c2-5e1f-4a36-9c08-2d6e8f1a3b57'),
        ),
        onDidReceiveNotificationResponse: _onResponse,
      );
      _ready = true;
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final response = launch?.notificationResponse;
      if (launch?.didNotificationLaunchApp == true && response != null) {
        Future.delayed(const Duration(milliseconds: 700), () => _onResponse(response));
      }
      store.addListener(_soon);
      await reschedule();
    } catch (e) {
      debugPrint('Notifications unavailable: $e');
    }
  }

  void _onResponse(NotificationResponse response) {
    final key = response.payload;
    if (key != null && key.isNotEmpty) onOpen?.call(key);
  }

  Future<bool> requestPermission() async {
    if (!_ready) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        final ok = await android.requestNotificationsPermission() ?? false;
        await android.requestExactAlarmsPermission();
        return ok;
      }
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) return await ios.requestPermissions(alert: true, badge: true, sound: true) ?? false;
      final mac = _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
      if (mac != null) return await mac.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    } catch (e) {
      debugPrint('Permission request failed: $e');
    }
    return true;
  }

  void _soon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 900), reschedule);
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'dearly_reminders',
      'Reminders and special days',
      channelDescription: 'Reminders, special days and letters that open',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      color: Color(0xFFE8365D),
    ),
    iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true, presentBanner: true, presentList: true),
    macOS: DarwinNotificationDetails(presentSound: true),
    windows: WindowsNotificationDetails(),
  );

  Future<void> reschedule() async {
    if (!_ready || kIsWeb) return;
    final previous = <String, String>{};
    try {
      final raw = store.device('scheduled');
      if (raw is String) previous.addAll((jsonDecode(raw) as Map).cast<String, String>());
    } catch (_) {}

    final wanted = <String, String>{};
    final byId = <String, Alert>{};
    if (store.notificationsOn && store.signedIn && remindersOn) {
      final now = DateTime.now();
      final alerts = [...store.alerts(limit: 48), ...?extraAlerts?.call().where((a) => a.at.isAfter(now))]..sort((a, b) => a.at.compareTo(b.at));
      for (final alert in alerts.take(48)) {
        final id = notificationIdFor(alert.key).toString();
        wanted[id] = '${alert.at.toIso8601String()}|${alert.title}|${alert.body}';
        byId[id] = alert;
      }
    }

    for (final id in previous.keys) {
      if (wanted.containsKey(id)) continue;
      try {
        await _plugin.cancel(id: int.parse(id));
      } catch (_) {}
    }

    for (final entry in wanted.entries.toList()) {
      if (previous[entry.key] == entry.value) continue;
      final alert = byId[entry.key]!;
      Future<void> schedule(AndroidScheduleMode mode) => _plugin.zonedSchedule(
        id: int.parse(entry.key),
        title: alert.title,
        body: alert.body,
        scheduledDate: tz.TZDateTime.from(alert.at, tz.local),
        notificationDetails: _details,
        androidScheduleMode: mode,
        payload: alert.key,
      );
      try {
        await schedule(AndroidScheduleMode.exactAllowWhileIdle);
      } catch (_) {
        try {
          await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
        } catch (e) {
          debugPrint('Could not schedule: $e');
          wanted.remove(entry.key);
        }
      }
    }
    store.setDevice('scheduled', jsonEncode(wanted));
  }

  Future<void> cancelAll() async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
    store.setDevice('scheduled', null);
  }
}
