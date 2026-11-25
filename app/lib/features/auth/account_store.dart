import 'dart:convert';

import 'package:drivelog/features/auth/auth_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 이 폰에 로그인 해 둔 계정들을 암호화 저장소에 보관한다.
/// 목록 전체를 JSON 문자열 하나로 'accounts' 키에 저장한다.
class AccountStore {
  AccountStore(this._storage);

  final FlutterSecureStorage _storage;
  static const _key = 'accounts';

  Future<List<SavedAccount>> readAll() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((item) => SavedAccount.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  /// 같은 사용자가 이미 있으면 그 자리에서 새 것으로 바꾼다(계정 고르기 순서 유지).
  Future<void> save(SavedAccount account) async {
    final accounts = await readAll();
    final index = accounts.indexWhere((a) => a.user.id == account.user.id);
    if (index == -1) {
      accounts.add(account);
    } else {
      accounts[index] = account;
    }
    await _writeAll(accounts);
  }

  Future<void> remove(String userId) async {
    final accounts = await readAll();
    accounts.removeWhere((a) => a.user.id == userId);
    await _writeAll(accounts);
  }

  Future<void> _writeAll(List<SavedAccount> accounts) async {
    final raw = jsonEncode(accounts.map((a) => a.toJson()).toList());
    return _storage.write(key: _key, value: raw);
  }
}

final accountStoreProvider = Provider<AccountStore>((ref) {
  return AccountStore(const FlutterSecureStorage());
});
