import 'package:drivelog/core/api/api_error.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/form_body.dart';
import 'package:drivelog/core/widgets/password_field.dart';
import 'package:drivelog/core/widgets/submit_button.dart';
import 'package:drivelog/features/auth/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 비밀번호 변경(설계서 38). 기사·대표 공용. 바꾸면 다른 기기는 로그아웃된다.
class PasswordChangeScreen extends ConsumerStatefulWidget {
  const PasswordChangeScreen({super.key});

  @override
  ConsumerState<PasswordChangeScreen> createState() =>
      _PasswordChangeScreenState();
}

class _PasswordChangeScreenState extends ConsumerState<PasswordChangeScreen> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _mismatch => _confirm.text.isNotEmpty && _confirm.text != _next.text;

  bool get _ready =>
      _current.text.isNotEmpty &&
      _next.text.isNotEmpty &&
      _confirm.text == _next.text;

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authRepositoryProvider)
          .changePassword(
            currentPassword: _current.text,
            newPassword: _next.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('비밀번호를 바꿨습니다.')));
      context.pop();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = _messageFor(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _messageFor(ApiError error) {
    if (error.kind == ApiErrorKind.network) return '서버에 연결할 수 없습니다.';
    if (error.hasCode('wrong_password')) return '현재 비밀번호가 맞지 않습니다.';
    if (error.hasCode('weak_password')) {
      return '새 비밀번호는 8자 이상, 영문과 숫자를 섞어 주세요.';
    }
    return '잠시 후 다시 시도해 주세요.';
  }

  @override
  Widget build(BuildContext context) {
    void refresh(String _) => setState(() {});
    return Scaffold(
      appBar: AppBar(title: const Text('비밀번호 변경')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          child: FormBody(
            fields: [
              PasswordField(
                label: '현재 비밀번호',
                controller: _current,
                onChanged: refresh,
              ),
              const SizedBox(height: 14),
              PasswordField(
                label: '새 비밀번호',
                controller: _next,
                isNew: true,
                onChanged: refresh,
              ),
              const SizedBox(height: 14),
              PasswordField(
                label: '새 비밀번호 확인',
                controller: _confirm,
                isNew: true,
                onChanged: refresh,
                errorText: _mismatch ? '새 비밀번호와 다름' : null,
              ),
              const SizedBox(height: 14),
              const Text(
                '8자 이상 · 영문과 숫자를 섞어서\n'
                '현재 비밀번호를 모르면 관리자에게 초기화 요청',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.6,
                ),
              ),
            ],
            bottom: SubmitButton(
              label: _loading ? '바꾸는 중…' : '변경',
              onPressed: _loading || !_ready ? null : _submit,
              error: _error,
            ),
          ),
        ),
      ),
    );
  }
}
