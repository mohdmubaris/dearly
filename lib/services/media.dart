import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

typedef Uploader = Future<void> Function(String path, Uint8List bytes);
typedef Downloader = Future<Uint8List> Function(String path);
typedef Remover = Future<void> Function(String path);

class Media extends ChangeNotifier {
  Media._(this._bytes, this._queue);

  final Box<Uint8List> _bytes;
  final Box<String> _queue;
  final _picker = ImagePicker();
  final Map<String, Future<Uint8List?>> _inflight = {};

  static const maxBytes = 8 * 1024 * 1024;

  Uploader? uploader;
  Downloader? downloader;
  Remover? remover;
  String? folder;

  static Future<Media> open() async =>
      Media._(await Hive.openBox<Uint8List>('media'), await Hive.openBox<String>('media_queue'));

  bool get hasCamera =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);

  Future<List<String>> pick({bool camera = false, bool single = false, bool upload = true}) async {
    final files = <XFile>[];
    try {
      if (camera) {
        final f = await _picker.pickImage(source: ImageSource.camera, maxWidth: 1800, maxHeight: 1800, imageQuality: 82);
        if (f != null) files.add(f);
      } else if (single) {
        final f = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1800, maxHeight: 1800, imageQuality: 82);
        if (f != null) files.add(f);
      } else {
        files.addAll(await _picker.pickMultiImage(maxWidth: 1800, maxHeight: 1800, imageQuality: 82, limit: 8));
      }
    } catch (e) {
      debugPrint('Photo picker: $e');
    }
    final out = <String>[];
    for (final f in files) {
      final bytes = await f.readAsBytes();
      if (bytes.lengthInBytes > maxBytes) continue;
      out.add(save(bytes, upload: upload));
    }
    return out;
  }

  String save(Uint8List bytes, {String? id, bool upload = true}) {
    final key = id ?? const Uuid().v4();
    _bytes.put(key, bytes);
    if (upload) {
      _queue.put('up|$key', '');
      unawaited(flush());
    }
    notifyListeners();
    return key;
  }

  Uint8List? cached(String id) => _bytes.get(id);

  Future<Uint8List?> load(String id) {
    final local = _bytes.get(id);
    if (local != null) return SynchronousFuture(local);
    final dl = downloader;
    final where = folder;
    if (dl == null || where == null) return SynchronousFuture(null);
    return _inflight.putIfAbsent(id, () async {
      try {
        final bytes = await dl('$where/$id');
        await _bytes.put(id, bytes);
        notifyListeners();
        return bytes;
      } catch (_) {
        return null;
      } finally {
        _inflight.remove(id);
      }
    });
  }

  void remove(String id) {
    _bytes.delete(id);
    _queue.delete('up|$id');
    _queue.put('del|$id', '');
    notifyListeners();
    unawaited(flush());
  }

  bool _flushing = false;

  Future<void> flush() async {
    final up = uploader;
    final rm = remover;
    final where = folder;
    if (_flushing || up == null || rm == null || where == null) return;
    _flushing = true;
    try {
      for (final key in _queue.keys.cast<String>().toList()) {
        final parts = key.split('|');
        if (parts.length != 2) {
          await _queue.delete(key);
          continue;
        }
        try {
          if (parts[0] == 'up') {
            final bytes = _bytes.get(parts[1]);
            if (bytes != null) await up('$where/${parts[1]}', bytes);
          } else {
            await rm('$where/${parts[1]}');
          }
          await _queue.delete(key);
        } catch (e) {
          debugPrint('Photo sync will retry: $e');
        }
      }
    } finally {
      _flushing = false;
    }
  }

  Future<void> clearLocal() async {
    await _bytes.clear();
    await _queue.clear();
    notifyListeners();
  }
}
