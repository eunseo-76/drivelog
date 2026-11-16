import 'package:drivelog/core/widgets/labeled_field.dart';
import 'package:flutter/material.dart';

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.label,
    required this.controller,
  });

  final String label;
  final TextEditingController controller;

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
      autofillHints: const [AutofillHints.password],
      suffix: TextButton(
        onPressed: () => setState(() => _hidden = !_hidden),
        child: Text(_hidden ? '보기' : '숨기기'),
      ),
    );
  }
}
