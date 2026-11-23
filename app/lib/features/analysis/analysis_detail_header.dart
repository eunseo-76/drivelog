import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/features/analysis/analysis_filter.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 분석 상세 화면 위쪽(설계서 18, 21, 22): ‹, [leading] + 제목, 아래 기간 · 차량.
/// 차량 상세처럼 제목이 차량이면 [showVehicle]을 끈다.
class AnalysisDetailHeader extends ConsumerWidget {
  const AnalysisDetailHeader({
    super.key,
    required this.title,
    this.leading,
    this.showVehicle = true,
  });

  final String title;
  final Widget? leading;
  final bool showVehicle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(analysisFilterProvider);
    final vehicles = ref.watch(allVehiclesProvider).value ?? const <Vehicle>[];
    final vehicle = vehicles.where((v) => v.id == filter.vehicleId).firstOrNull;
    final subtitle = [
      periodLabel(filter.period, dateOnly(DateTime.now())),
      if (showVehicle)
        vehicle == null ? '차량 전체' : '${vehicle.modelName} ${vehicle.name}',
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.pop(),
            behavior: HitTestBehavior.opaque,
            child: const SizedBox(
              width: 44,
              height: 44,
              child: Center(child: Text('‹', style: TextStyle(fontSize: 22))),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (leading case final leading?) ...[
                      leading,
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
