import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// PIN을 그대로 두지 않고 솔트 + SHA-256 해시로 저장한 값(ADR 0005).
class PinHash {
  const PinHash({required this.salt, required this.hash});

  final String salt;
  final String hash;

  /// 새 PIN을 무작위 솔트와 함께 해시한다.
  factory PinHash.create(String pin) {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    final salt = base64Encode(bytes);
    return PinHash(salt: salt, hash: _digest(salt, pin));
  }

  bool matches(String pin) => _digest(salt, pin) == hash;

  static String _digest(String salt, String pin) {
    return sha256.convert(utf8.encode('$salt:$pin')).toString();
  }

  factory PinHash.fromJson(Map<String, dynamic> json) {
    return PinHash(salt: json['salt'] as String, hash: json['hash'] as String);
  }

  Map<String, dynamic> toJson() => {'salt': salt, 'hash': hash};
}
