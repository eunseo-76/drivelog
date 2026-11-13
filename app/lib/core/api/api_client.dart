import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 서버 주소. 개발 중에는 adb reverse 로 PC의 8000번과 연결됨

const apiBaseUrl = 'http://127.0.0.1:8000/api/v1/';

/// 앱 전체가 함께 쓰는 HTTP 클라이언트
final dioProvider = Provider<Dio>((ref) {
  return Dio(
    BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );
});
