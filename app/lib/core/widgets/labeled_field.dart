import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.obscureText = false,
    this.suffix,
    this.autofillHints,
    this.keyboardType,
    this.inputFormatters,
    this.trailingText,
    this.errorText,
    this.onChanged,
    this.readOnly = false,
  });

  final String label;

  final TextEditingController controller;
  final bool obscureText;
  final Widget? suffix;
  final Iterable<String>? autofillHints;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? trailingText;

  /// 칸 바로 아래 빨간 안내. 예: 새 비밀번호와 다름
  final String? errorText;
  final ValueChanged<String>? onChanged;

  /// 고칠 수 없는 칸(회색 바탕). 예: 비밀번호로 다시 로그인의 아이디
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide(
        color: readOnly ? AppColors.borderSoft : AppColors.primary,
        width: 1.5,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            if (trailingText != null)
              Text(
                trailingText!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          onChanged: onChanged,
          readOnly: readOnly,
          obscureText: obscureText,
          autofillHints: autofillHints,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          style: TextStyle(
            fontSize: 18,
            color: readOnly ? AppColors.textSecondary : AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            filled: readOnly,
            fillColor: AppColors.fill,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
            enabledBorder: border,
            focusedBorder: border,
            suffixIcon: suffix,
          ),
        ),
        if (errorText case final error?) ...[
          const SizedBox(height: 6),
          Text(
            error,
            style: const TextStyle(fontSize: 12, color: AppColors.error),
          ),
        ],
      ],
    );
  }
}
