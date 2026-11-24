import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:flutter/material.dart';

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.label,
    required this.controller,
    this.errorText,
    this.isNew = false,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final String? errorText;

  /// 새로 정하는 비밀번호면 true. 자동 완성이 새 비밀번호로 제안한다.
  final bool isNew;
  final ValueChanged<String>? onChanged;

  @override
  State<StatefulWidget> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return LabeledField(
      label: widget.label,
      controller: widget.controller,
      obscureText: _hidden,
      errorText: widget.errorText,
      onChanged: widget.onChanged,
      autofillHints: [
        widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
      ],
      suffix: TextButton(
        onPressed: () => setState(() => _hidden = !_hidden),
        child: Text(_hidden ? '보기' : '숨기기'),
      ),
    );
  }
}
