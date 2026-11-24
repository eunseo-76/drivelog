import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// PIN 숫자 패드(3×4). 1~9, 빈칸, 0, 지우기.
class PinPad extends StatelessWidget {
  const PinPad({super.key, required this.onDigit, required this.onDelete});

  final ValueChanged<String> onDigit;
  final VoidCallback onDelete;

  static const _rows = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['', '0', '지우기'],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 10,
      children: [
        for (final row in _rows)
          Row(
            spacing: 10,
            children: [for (final key in row) Expanded(child: _key(key))],
          ),
      ],
    );
  }

  Widget _key(String key) {
    if (key.isEmpty) return const SizedBox(height: 64);
    if (key == '지우기') {
      return _PinKey(
        label: key,
        background: AppColors.background,
        fontSize: 16,
        fontWeight: FontWeight.w500,
        onTap: onDelete,
      );
    }
    return _PinKey(
      label: key,
      background: AppColors.fill,
      fontSize: 26,
      fontWeight: FontWeight.w700,
      onTap: () => onDigit(key),
    );
  }
}

class _PinKey extends StatelessWidget {
  const _PinKey({
    required this.label,
    required this.background,
    required this.fontSize,
    required this.fontWeight,
    required this.onTap,
  });

  final String label;
  final Color background;
  final double fontSize;
  final FontWeight fontWeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: fontWeight,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
