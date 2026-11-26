import 'package:dio/dio.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 서버 주소. 빌드할 때 --dart-define=API_BASE_URL로 넣고, 없으면 개발용(adb reverse로 PC의 8000번)
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://127.0.0.1:8000/api/v1/',
);

/// 앱 전체가 함께 쓰는 HTTP 클라이언트
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        // 잠긴 계정의 토큰을 지울 때처럼 요청에 이미 토큰을 붙였으면 그대로 둔다.
        final token = ref.read(currentAccountProvider)?.token;
        if (token != null) {
          options.headers.putIfAbsent('Authorization', () => 'Token $token');
        }
        handler.next(options);
      },
      onError: (error, handler) {
        // 퇴사(계정 비활성)나 토큰 만료: 그 계정을 폰에서 지운다. 화면은 router가 옮긴다.
        final account = ref.read(currentAccountProvider);
        final sentToken = error.requestOptions.headers['Authorization'];
        if (error.response?.statusCode == 401 &&
            account != null &&
            sentToken == 'Token ${account.token}') {
          ref.read(accountsProvider.notifier).remove(account.user.id);
        }
        handler.next(error);
      },
    ),
  );
  return dio;
});
