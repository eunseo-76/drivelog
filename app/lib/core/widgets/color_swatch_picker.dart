import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/customer_chip.dart';
import 'package:flutter/material.dart';

/// 고객사 칩 색 값(서버 Customer.color)과 이름
const customerColorNames = {
  'red': '빨강',
  'orange': '주황',
  'green': '초록',
  'purple': '보라',
  'blue': '파랑',
  'gray': '회색',
};

/// 칩 색 고르기(노션식). 칩 바탕색 네모에 칩 글자색으로 '가'. 고른 색은 검은 테두리.
class ColorSwatchPicker extends StatelessWidget {
  const ColorSwatchPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final MapEntry(key: color, value: name)
            in customerColorNames.entries)
          _Swatch(
            color: color,
            name: name,
            selected: color == selected,
            onTap: () => onSelected(color),
          ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String color;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = customerColors(color);
    final border = selected
        ? Border.all(color: AppColors.primary, width: 2)
        : Border.all(color: colors.text.withValues(alpha: 0.33));
    return Semantics(
      label: name,
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.bg,
            border: border,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '가',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: colors.text,
            ),
          ),
        ),
      ),
    );
  }
}
