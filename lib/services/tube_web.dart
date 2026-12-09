import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('document')
external JSObject get _document;

bool tubeSeek(double seconds) {
  try {
    final list = _document.callMethod<JSObject>('querySelectorAll'.toJS, 'iframe[id^="youtube-"]'.toJS);
    final count = (list['length'] as JSNumber).toDartInt;
    for (var i = count - 1; i >= 0; i--) {
      final frame = list.callMethod<JSObject?>('item'.toJS, i.toJS);
      if (frame == null || (frame['isConnected'] as JSBoolean?)?.toDart != true) continue;
      final window = frame['contentWindow'];
      if (window == null || !window.isA<JSObject>()) continue;
      final player = (window as JSObject)['player'];
      if (player == null || !player.isA<JSObject>()) continue;
      final p = player as JSObject;
      if (!p.has('seekTo')) continue;
      p.callMethod<JSAny?>('seekTo'.toJS, seconds.toJS, true.toJS);
      return true;
    }
  } catch (_) {}
  return false;
}
