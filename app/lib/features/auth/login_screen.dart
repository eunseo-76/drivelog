import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/labeled_field.dart';
import '../../core/widgets/password_field.dart';
import '../../core/widgets/primary_button.dart';
import 'auth_repository.dart';

/// 로그인 화면
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .login(
            username: _usernameController.text.trim(),
            password: _passwordController.text,
          );
      if (!mounted) return;
      context.go('/shift/start');
    } on DioException catch (e) {
      if (!mounted) return;
      // TODO: 4-1-4에서 code별 안내로 바꾼다.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('로그인 실패: ${e.response?.statusCode ?? e.type}')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 64, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '두발',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 28),
              LabeledField(
                label: '아이디',
                controller: _usernameController,
                autofillHints: const [AutofillHints.username],
              ),
              const SizedBox(height: 14),
              PasswordField(label: '비밀번호', controller: _passwordController),
              const SizedBox(height: 28),
              const Text(
                '비밀번호 분실 시 관리자에게 문의하세요.',
                style: TextStyle(fontSize: 13, color: Color(0xFF666666)),
              ),
              const Spacer(),
              PrimaryButton(
                label: _loading ? '로그인 중…' : '로그인',
                onPressed: _loading ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
