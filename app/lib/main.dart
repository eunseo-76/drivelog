import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/api/api_client.dart';
import 'features/auth/account_store.dart';
import 'features/auth/auth_models.dart';

void main() {
  runApp(const ProviderScope(child: DrivelogApp()));
}

class DrivelogApp extends StatelessWidget {
  const DrivelogApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(title: '두발 운행 기록', home: LoginTestPage());
  }
}

/// TODO: 임시. 서버 연결 확인용. 로그인 화면을 만들면 지운다. 계정을 넣은 채로 커밋하지 않는다.
const _testUsername = '';
const _testPassword = '';

class LoginTestPage extends ConsumerWidget {
  const LoginTestPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('서버 연결 시험')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton(
              onPressed: () => _login(context, ref),
              child: const Text('로그인 보내기'),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => _showSaved(context, ref),
              child: const Text('저장된 계정 보기'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _login(BuildContext context, WidgetRef ref) async {
    final dio = ref.read(dioProvider);
    String message;
    try {
      final response = await dio.post(
        'auth/login/',
        data: {'username': _testUsername, 'password': _testPassword},
      );
      final result = LoginResult.fromJson(
        response.data as Map<String, dynamic>,
      );
      await ref
          .read(accountStoreProvider)
          .save(SavedAccount(user: result.user, token: result.token));
      debugPrint('로그인 성공, 저장함: ${result.user.name}');
      message = '성공, 저장함: ${result.user.name}';
    } on DioException catch (e) {
      debugPrint('로그인 실패: ${e.response?.statusCode} ${e.response?.data}');
      message = '실패: ${e.response?.statusCode ?? e.type}';
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showSaved(BuildContext context, WidgetRef ref) async {
    final accounts = await ref.read(accountStoreProvider).readAll();
    final names = accounts.map((a) => a.user.name).join(', ');
    debugPrint('저장된 계정 ${accounts.length}개: $names');
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('저장된 계정 ${accounts.length}개: $names')),
    );
  }
}
