import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 회색 바탕 위 칸 고르기. 고른 칸은 흰 바탕 + 굵은 글자.
class SegmentedControl extends StatelessWidget {
  const SegmentedControl({
    super.key,
    required this.labels,
    required this.current,
    required this.onSelect,
  });

  final List<String> labels;
  final int current;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          for (final (index, label) in labels.indexed) ...[
            if (index > 0) const SizedBox(width: 4),
            Expanded(
              child: GestureDetector(
                onTap: () => onSelect(index),
                child: Container(
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: index == current ? AppColors.background : null,
                    borderRadius: BorderRadius.circular(8),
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
