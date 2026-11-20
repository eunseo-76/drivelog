import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';

/// 화면 맨 아래 제출 버튼. 실패하면 버튼 바로 위에 오류 문구를 띄운다.
class SubmitButton extends StatelessWidget {
  const SubmitButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.error,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) ...[
          Text(
            error,
            style: const TextStyle(fontSize: 14, color: AppColors.error),
          ),
          const SizedBox(height: 12),
        ],
        PrimaryButton(label: label, onPressed: onPressed),
      ],
    );
  }
}
