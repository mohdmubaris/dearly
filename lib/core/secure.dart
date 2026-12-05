import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

String newSalt() {
  final r = Random.secure();
  return base64Url.encode(List<int>.generate(16, (_) => r.nextInt(256)));
}

String hashSecret(String secret, String salt) {
  List<int> bytes = utf8.encode('$salt:$secret');
  for (var i = 0; i < 4000; i++) {
    bytes = sha256.convert(bytes).bytes;
  }
  return base64Url.encode(bytes);
}

String sixDigits() {
  final r = Random.secure();
  return List.generate(6, (_) => r.nextInt(10)).join();
}
