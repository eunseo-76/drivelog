import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 회색 바탕 위에 [fraction](0~1)만큼 칠한 가로 막대.
class ProportionBar extends StatelessWidget {
  const ProportionBar({
    super.key,
    required this.fraction,
    required this.color,
    this.height = 16,
    this.radius = 4,
  });

  final double fraction;
  final Color color;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: FractionallySizedBox(
        widthFactor: fraction,
        heightFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(radius),
          ),
        ),
      ),
    );
  }
}
