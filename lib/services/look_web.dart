import 'dart:js_interop';

extension type _Storage(JSObject _) implements JSObject {
  external void setItem(String key, String value);
}

@JS('localStorage')
external _Storage get _storage;

void saveBrowserLook(String value) {
  try {
    _storage.setItem('ourly-look', value);
  } catch (_) {}
}
