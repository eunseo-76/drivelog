import 'package:dio/dio.dart';
import 'package:drivelog/core/api/api_client.dart';
import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/features/auth/account_store.dart';
import 'package:drivelog/features/auth/auth_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 로그인 담당. 서버에 로그인하고, 성공하면 핸드폰에 계정을 저장한다.
class AuthRepository {
  AuthRepository(this._dio, this._accounts);

  final Dio _dio;
  final AccountStore _accounts;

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
      await _accounts.save(account);
      return account;
    } on DioException catch (e) {
      throw ApiError.fromDio(e);
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(dioProvider),
    ref.watch(accountStoreProvider),
  );
});
