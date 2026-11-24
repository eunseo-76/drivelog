import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// PIN 자리 동그라미. [filled]개를 채우고, [error]면 빨간 테두리.
class PinDots extends StatelessWidget {
  const PinDots({
    super.key,
    required this.length,
    required this.filled,
    this.error = false,
  });

  final int length;
  final int filled;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error ? AppColors.error : AppColors.textPrimary;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 22,
      children: [
        for (var i = 0; i < length; i++)
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2),
              color: i < filled ? color : AppColors.background,
            ),
          ),
      ],
    );
  }
}
