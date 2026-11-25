import 'package:dio/dio.dart';
import 'package:drivelog/core/api/api_client.dart';
import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/auth/auth_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 로그인 담당. 서버에 로그인하고, 성공하면 핸드폰에 계정을 저장한다.
class AuthRepository {
  AuthRepository(this._dio, this._ref);

  final Dio _dio;
  final Ref _ref;

  Future<SavedAccount> login({
    required String username,
    required String password,
  }) async {
    try {
      final response = await _dio.post(
        'auth/login/',
        data: {'username': username, 'password': password},
      );
      final result = LoginResult.fromJson(
        response.data as Map<String, dynamic>,
      );
      final account = SavedAccount(user: result.user, token: result.token);
      await _ref.read(accountsProvider.notifier).save(account);
      // 비밀번호로 본인 확인이 끝났으니 PIN 없이 바로 이 계정을 쓴다.
      _ref.read(currentAccountProvider.notifier).select(account);
      return account;
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }

  /// 지금 계정을 로그아웃한다.
  Future<void> logout() async {
    final account = _ref.read(currentAccountProvider);
    if (account != null) await removeFromPhone(account);
  }

  /// 서버 토큰을 지우고 이 폰에서 계정을 지운다. 로그아웃, 계정 고르기의 '이 폰에서 지우기'.
  /// 서버에 닿지 않아도 폰에서는 지운다(토큰은 90일 뒤 저절로 만료).
  Future<void> removeFromPhone(SavedAccount account) async {
    final token = account.token;
    if (token != null) await _revoke(token);
    await _ref.read(accountsProvider.notifier).remove(account.user.id);
  }

  /// PIN으로 계정을 연다. 5번째로 틀려 잠기면 버린 토큰을 서버에서도 지운다.
  Future<PinResult> unlock(SavedAccount account, String pin) async {
    final token = account.token;
    final result = await _ref
        .read(accountsProvider.notifier)
        .checkPin(account, pin);
    switch (result) {
      case PinOk():
        _ref
            .read(currentAccountProvider.notifier)
            .select(account.copyWith(pinFails: 0));
      case PinLocked():
        if (token != null) await _revoke(token);
      case PinWrong():
        break;
    }
    return result;
  }

  /// 이 폰에서 버린 토큰을 서버에서 지운다. 서버에 닿지 않으면 90일 뒤 만료.
  Future<void> _revoke(String token) async {
    try {
      await _dio.post(
        'auth/logout/',
        options: Options(headers: {'Authorization': 'Token $token'}),
      );
    } on DioException {
      // 폰에서는 이미 버렸으니 서버 실패는 넘어간다.
    }
  }

  /// 내 비밀번호를 바꾼다. 다른 기기는 서버가 로그아웃시킨다.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _dio.post(
        'auth/password/',
        data: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(dioProvider), ref);
});
