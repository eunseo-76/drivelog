import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 회색 바탕 위 칸 고르기. 고른 칸은 흰 바탕 + 굵은 글자.
class SegmentedControl extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.labels,
    required this.current,
    required this.onSelect,
    this.itemWidth,
  });

  final List<String> labels;
  final int current;
  final ValueChanged<int> onSelect;

  /// 칸 너비. 있으면 작게(높이 30) 내용만큼, 없으면 줄 전체를 나눈다.
  final double? itemWidth;

  @override
  Widget build(BuildContext context) {
    final compact = itemWidth != null;
    Widget cell(Widget child) => compact
        ? SizedBox(width: itemWidth, child: child)
        : Expanded(child: child);
    return Container(
      padding: EdgeInsets.all(compact ? 2 : 3),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(compact ? 8 : 10),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          for (final (index, label) in labels.indexed) ...[
            if (index > 0) SizedBox(width: compact ? 2 : 4),
            cell(
              GestureDetector(
                onTap: () => onSelect(index),
                child: Container(
                  height: compact ? 30 : 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: index == current ? AppColors.background : null,
                    borderRadius: BorderRadius.circular(compact ? 6 : 8),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: index == current
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: index == current
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
