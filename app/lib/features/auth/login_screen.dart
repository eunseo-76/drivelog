import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:drivelog/core/widgets/password_field.dart';
import 'package:drivelog/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';

/// 로그인 화면
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<StatefulWidget> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    debugPrint('아이디: ${_usernameController.text}');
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
              PrimaryButton(label: '로그인', onPressed: _submit),
            ],
          ),
        ),
      ),
    );
  }
}
