import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 숫자 칸 하나: 큰 숫자 + 작은 이름.
typedef StatItem = ({String value, String label});

/// 숫자 칸 크기. large: 기사 화면, medium: 현황(13), small: 대표 회차 목록(35).
enum StatSize {
  large(gap: 8, radius: 12, padding: 12, value: 24, label: 12, spacing: 2),
  medium(gap: 6, radius: 8, padding: 8, value: 18, label: 11, spacing: 0),
  small(gap: 6, radius: 8, padding: 6, value: 16, label: 11, spacing: 0);

  const StatSize({
    required this.gap,
    required this.radius,
    required this.padding,
    required this.value,
    required this.label,
    required this.spacing,
  });

  final double gap;
  final double radius;
  final double padding;
  final double value;
  final double label;
  final double spacing;
}

/// 회색 숫자 칸을 한 줄로 나란히. 예: 3 회차 · 5건 인수
class StatRow extends StatelessWidget {
  const StatRow({super.key, required this.items, this.size = StatSize.large});

  final List<StatItem> items;
  final StatSize size;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (index, item) in items.indexed) ...[
          if (index > 0) SizedBox(width: size.gap),
          Expanded(
            child: _StatCell(item: item, size: size),
          ),
        ],
      ],
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.item, required this.size});

  final StatItem item;
  final StatSize size;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(size.radius),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: size.padding),
        child: Column(
          children: [
            Text(
              item.value,
              style: TextStyle(
                fontSize: size.value,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (size.spacing > 0) SizedBox(height: size.spacing),
            Text(
              item.label,
              style: TextStyle(
                fontSize: size.label,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
