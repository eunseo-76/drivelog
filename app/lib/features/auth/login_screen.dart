import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:drivelog/core/widgets/form_body.dart';
import 'package:drivelog/core/widgets/password_field.dart';
import 'package:drivelog/core/widgets/submit_button.dart';
import 'package:drivelog/core/widgets/text_link.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/auth/auth_models.dart';
import 'package:drivelog/features/auth/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 비밀번호로 다시 로그인하는 까닭(설계서 45)
enum ReloginReason { forgot, locked }

/// 로그인 화면(설계서 25). [userId]가 있으면 그 계정의 비밀번호로 다시 로그인(설계서 45).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.userId, this.reason});

  final String? userId;
  final ReloginReason? reason;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false;
  String? _error;

  /// 비밀번호로 다시 로그인할 계정. 처음 로그인이면 null.
  SavedAccount? _relogin;

  @override
  void initState() {
    super.initState();
    final accounts = ref.read(accountsProvider).value ?? const [];
    final found = accounts.where((a) => a.user.id == widget.userId);
    _relogin = found.firstOrNull;
    _usernameController.text = _relogin?.user.username ?? '';
  }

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
      context.go('/landing');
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
    final relogin = _relogin;
    final manyAccounts = (ref.watch(accountsProvider).value?.length ?? 0) > 1;
    return Scaffold(
      appBar: canPop ? AppBar() : null,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(24, canPop ? 8 : 64, 24, 28),
          child: FormBody(
            fields: [
              const Text(
                '두발',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 28),
              if (relogin != null) ...[
                _ReloginNotice(
                  name: relogin.user.name,
                  reason: widget.reason ?? ReloginReason.forgot,
                ),
                const SizedBox(height: 28),
              ],
              LabeledField(
                label: '아이디',
                controller: _usernameController,
                readOnly: relogin != null,
                autofillHints: const [AutofillHints.username],
              ),
              const SizedBox(height: 14),
              PasswordField(label: '비밀번호', controller: _passwordController),
              const SizedBox(height: 28),
              const Text(
                '비밀번호 분실 시 관리자에게 문의하세요.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
            bottom: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SubmitButton(
                  label: _loading ? '로그인 중…' : '로그인',
                  onPressed: _loading ? null : _submit,
                  error: _error,
                ),
                if (relogin != null && manyAccounts)
                  Center(
                    child: TextLink(
                      label: '계정 바꾸기',
                      onTap: () => context.go('/accounts'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 비밀번호로 다시 로그인하는 까닭 안내 상자
class _ReloginNotice extends StatelessWidget {
  const _ReloginNotice({required this.name, required this.reason});

  final String name;
  final ReloginReason reason;

  @override
  Widget build(BuildContext context) {
    const bold = TextStyle(fontWeight: FontWeight.w700);
    final spans = switch (reason) {
      ReloginReason.forgot => [
        TextSpan(text: name, style: bold),
        const TextSpan(text: ' 계정을 비밀번호로 확인합니다.\n로그인하면 PIN을 새로 만듭니다.'),
      ],
      ReloginReason.locked => [
        const TextSpan(text: 'PIN을 5번 틀려서 '),
        TextSpan(text: name, style: bold),
        const TextSpan(text: ' 계정이 잠겼습니다.\n비밀번호로 다시 로그인하세요.'),
      ],
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text.rich(
        TextSpan(children: spans),
        style: const TextStyle(fontSize: 14, height: 1.6),
      ),
    );
  }
}
