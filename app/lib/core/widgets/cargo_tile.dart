import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/customer_chip.dart';
import 'package:flutter/material.dart';

/// 물건 카드: 고객사 칩 + 제목 / 경로. 예: [KP] BK 10 LOT · (TLB) TLB → 테라
class CargoTile extends StatelessWidget {
  const CargoTile({
    super.key,
    required this.customerLabel,
    required this.customerColor,
    required this.title,
    required this.route,
    this.footer,
    this.highlighted = false,
  });

  final String customerLabel;
  final String customerColor;
  final String title;
  final String route;
  final Widget? footer;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: highlighted ? AppColors.fillStrong : AppColors.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CustomerChip(label: customerLabel, color: customerColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              route,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            if (footer case final footer?) ...[
              const SizedBox(height: 10),
              footer,
            ],
          ],
        ),
      ),
    );
  }
}
