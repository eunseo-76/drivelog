import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 주의 꼬리표(연주황). 예: 기지 다름
class WarningTag extends StatelessWidget {
  const WarningTag({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.warning.bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.warning.text,
          ),
        ),
      ),
    );
  }
}
