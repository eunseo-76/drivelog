import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 숫자 칸 하나: 큰 숫자 + 작은 이름.
typedef StatItem = ({String value, String label});

/// 회색 숫자 칸을 한 줄로 나란히. compact는 대표 회차 목록(35)의 작은 칸.
class StatRow extends StatelessWidget {
  const StatRow({super.key, required this.items, this.compact = false});

  final List<StatItem> items;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (index, item) in items.indexed) ...[
          if (index > 0) SizedBox(width: compact ? 6 : 8),
          Expanded(
            child: _StatCell(item: item, compact: compact),
          ),
        ],
      ],
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.item, required this.compact});

  final StatItem item;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(compact ? 8 : 12),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 6 : 12),
        child: Column(
          children: [
            Text(
              item.value,
              style: TextStyle(
                fontSize: compact ? 16 : 24,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (!compact) const SizedBox(height: 2),
            Text(
              item.label,
              style: TextStyle(
                fontSize: compact ? 11 : 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
