import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:home_widget/home_widget.dart';

import '../core/config.dart';
import '../core/dates.dart';
import '../core/models.dart';
import '../data/store.dart';
import '../ui/motion.dart';
import '../ui/theme.dart';

class WidgetBridge {
  WidgetBridge(this.store);

  final Store store;
  Timer? _debounce;
  String? _last;
  StreamSubscription<Uri?>? _clicks;

  void Function(String target)? onOpen;

  static const _mac = MethodChannel('app.dearly/widgets');

  static bool get _mobile =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  static bool get _macos => !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  static String _hex(int argb) => '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  static Map<String, String> snapshot(Store store) {
    final accent = accentOf(store.accent);
    if (!store.signedIn) {
      return {
        'names': AppConfig.appName,
        'days': '',
        'days_label': 'Open Dearly to begin',
        'since': '',
        'next_title': '',
        'next_when': '',
        'next_date': '',
        'note': '',
        'note_from': '',
        'mood': '',
        'accent': _hex(accent.primary.toARGB32()),
        'accent2': _hex(accent.secondary.toARGB32()),
      };
    }
    final days = store.daysTogether;
    final since = store.since;
    final next = store.nextDay;
    final note = store.pinnedNote;
    final mood = store.moodOf(store.partnerId);
    final me = store.myFirst.isEmpty ? 'Me' : store.myFirst;
    return {
      'names': '$me & ${store.partnerFirst}',
      'days': days == null ? '' : CountUp.format(days),
      'days_label': days == null ? 'Add your start date' : (days == 1 ? 'day together' : 'days together'),
      'since': since == null ? '' : 'Since ${longDate(since)}',
      'next_title': next?.title ?? '',
      'next_when': next == null ? '' : inDays(next.daysLeft),
      'next_date': next == null ? '' : longDate(next.date),
      'note': note?.text ?? '',
      'note_from': note == null ? '' : 'From ${store.nameOf(note.author)}',
      'mood': mood == null ? '' : choiceOf(moods, mood.s('mood')).label,
      'accent': _hex(accent.primary.toARGB32()),
      'accent2': _hex(accent.secondary.toARGB32()),
    };
  }

  Future<void> init() async {
    if (!_mobile && !_macos) return;
    if (_mobile) {
      try {
        await HomeWidget.setAppGroupId(AppConfig.appGroupId);
        final launch = await HomeWidget.initiallyLaunchedFromHomeWidget();
        if (launch != null) Future.delayed(const Duration(milliseconds: 700), () => _open(launch));
        _clicks = HomeWidget.widgetClicked.listen(_open);
      } catch (e) {
        debugPrint('Widgets unavailable: $e');
      }
    }
    store.addListener(_soon);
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
  }

  void _soon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 800), push);
  }

  Future<void> push() async {
    if (!_mobile && !_macos) return;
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
      if (defaultTargetPlatform == TargetPlatform.android) {
        for (final receiver in AppConfig.androidWidgets) {
          await HomeWidget.updateWidget(qualifiedAndroidName: receiver);
        }
      } else {
        for (final kind in AppConfig.iosWidgets) {
          await HomeWidget.updateWidget(iOSName: kind);
        }
      }
    } catch (e) {
      debugPrint('Widget update skipped: $e');
    }
  }
}
