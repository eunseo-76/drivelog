import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 인수·인계 종류 이름. kind는 pickup, dropoff, partial_dropoff.
String kindLabel(String kind) => switch (kind) {
  'pickup' => '인수',
  'partial_dropoff' => '일부 인계',
  _ => '인계',
};

/// 인수(파랑) / 인계(진회색) 꼬리표.
class KindTag extends StatelessWidget {
  const KindTag({super.key, required this.kind});

  final String kind;

  @override
  Widget build(BuildContext context) {
    final tag = kind == 'pickup' ? AppColors.pickupTag : AppColors.dropoffTag;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tag.bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        child: Text(
          kindLabel(kind),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: tag.text,
          ),
        ),
      ),
    );
  }
}
