import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:window_manager/window_manager.dart';

class Desktop {
  static bool get isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.linux);

  static final mini = ValueNotifier<bool>(false);
  static Rect? _restore;
  static bool _ready = false;

  static const _size = Size(1180, 800);
  static const _minSize = Size(380, 560);
  static const _miniSize = Size(330, 430);

  static Future<void> init() async {
    if (!isDesktop) return;
    try {
      await windowManager.ensureInitialized();
      const options = WindowOptions(size: _size, minimumSize: _minSize, center: true, title: 'Dearly');
      await windowManager.waitUntilReadyToShow(options, () async {
        await windowManager.show();
        await windowManager.focus();
      });
      _ready = true;
    } catch (e) {
      debugPrint('Window setup skipped: $e');
    }
  }

  static Future<void> setMini(bool on) async {
    if (!isDesktop || on == mini.value) return;
    if (_ready) {
      try {
        if (on) {
          _restore = await windowManager.getBounds();
          await windowManager.setMinimumSize(const Size(280, 360));
          await windowManager.setSize(_miniSize, animate: true);
          await windowManager.setAlwaysOnTop(true);
        } else {
          await windowManager.setAlwaysOnTop(false);
          await windowManager.setMinimumSize(_minSize);
          if (_restore != null) {
            await windowManager.setBounds(_restore, animate: true);
          } else {
            await windowManager.setSize(_size, animate: true);
          }
        }
      } catch (e) {
        debugPrint('Mini window: $e');
      }
    }
    mini.value = on;
  }
}
