import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 서버 Customer.color 값(red, green 등)에 맞는 색 묶음. 모르는 값은 회색.
CustomerColors customerColors(String color) => switch (color) {
  'red' => AppColors.customerRed,
  'orange' => AppColors.customerOrange,
  'green' => AppColors.customerGreen,
  'purple' => AppColors.customerPurple,
  'blue' => AppColors.customerBlue,
  _ => AppColors.customerGray,
};

typedef CustomerColors = ({Color bg, Color text, Color bar});

/// 고객사 짧은 이름 칩. [color]는 서버 Customer.color 값(red, green 등).
class CustomerChip extends StatelessWidget {
  const CustomerChip({super.key, required this.label, required this.color});

  final String label;
  final String color;

  @override
  Widget build(BuildContext context) {
    final colors = customerColors(color);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: colors.text,
          ),
        ),
      ),
    );
  }
}
