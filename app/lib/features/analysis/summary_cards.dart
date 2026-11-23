import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 숫자 카드 하나: 이름, 큰 숫자, 아래 작은 설명.
typedef SummaryItem = ({String label, String value, String sub});

/// 분석 위쪽 숫자 카드를 한 줄로 나란히(설계서 14).
class SummaryCards extends StatelessWidget {
  const SummaryCards({super.key, required this.items});

  final List<SummaryItem> items;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (index, item) in items.indexed) ...[
          if (index > 0) const SizedBox(width: 8),
          Expanded(child: _SummaryCard(item: item)),
        ],
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.item});

  final SummaryItem item;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 11, color: AppColors.textSecondary);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              item.value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ),
          Text(item.sub, style: small, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}
