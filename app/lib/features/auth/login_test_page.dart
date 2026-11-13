import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_client.dart';
import 'account_store.dart';
import 'auth_models.dart';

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
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => context.go('/shift/start'),
              child: const Text('근무 시작 화면'),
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
