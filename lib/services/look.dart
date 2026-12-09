import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../ui/style.dart';
import 'look_none.dart' if (dart.library.js_interop) 'look_web.dart';

void keepLook(Store store) {
  var last = '';
  String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  void save() {
    final id = store.themeAccent;
    final mode = store.themeMode;
    final key = '$id ${mode.name}';
    if (key == last) return;
    last = key;
    store.setDevice('lookAccent', id);
    final accent = accentOf(id);
    final colours = [accent.primary, accent.secondary, paletteFor(accent, Brightness.light).bg, paletteFor(accent, Brightness.dark).bg];
    saveBrowserLook([...colours.map(hex), mode.name].join(' '));
  }

  store.addListener(save);
  save();
}
