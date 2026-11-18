import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:drivelog/core/widgets/password_field.dart';
import 'package:drivelog/core/widgets/primary_button.dart';
import 'package:drivelog/features/auth/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
  String? _error;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) {
      setState(() => _error = '아이디와 비밀번호를 입력하세요.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .login(username: username, password: password);
      if (!mounted) return;
      context.go('/shift/start');
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = _messageFor(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _messageFor(ApiError error) {
    if (error.kind == ApiErrorKind.network) {
      return '서버에 연결할 수 없습니다.';
    }
    if (error.hasCode('authorization')) {
      return '아이디 또는 비밀번호를 확인해 주세요.';
    }
    return '잠시 후 다시 시도해 주세요.';
  }

  @override
  Widget build(BuildContext context) {
    final canPop = context.canPop();
    return Scaffold(
      appBar: canPop ? AppBar() : null,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, canPop ? 8 : 64, 24, 28),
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
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const Spacer(),
              if (_error != null) ...[
                Text(
                  _error!,
                  style: const TextStyle(fontSize: 14, color: AppColors.error),
                ),
                const SizedBox(height: 12),
              ],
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
