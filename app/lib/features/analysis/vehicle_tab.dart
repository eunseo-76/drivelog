import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/stacked_bar.dart';
import 'package:drivelog/features/analysis/analysis_card.dart';
import 'package:drivelog/features/analysis/analysis_filter.dart';
import 'package:drivelog/features/analysis/analysis_models.dart';
import 'package:drivelog/features/analysis/analysis_repository.dart';
import 'package:drivelog/features/analysis/analysis_tab_body.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 분석 · 차량 탭(설계서 17): 맨 위 합계 한 줄, 차량 카드. km 많은 순.
class VehicleTab extends ConsumerWidget {
  const VehicleTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(analysisFilterProvider);
    return AnalysisTabBody(
      provider: vehicleAnalysisProvider(filter),
      builder: (rows) => [
        if (rows.isEmpty)
          const AnalysisEmpty()
        else ...[
          AnalysisTotalLine(text: _total(rows)),
          for (final row in rows) ...[
            const SizedBox(height: 10),
            VehicleCard(row: row),
          ],
        ],
      ],
    );
  }
}

/// "3대 · 근무 32회 · 1,234km".
String _total(List<VehicleRow> rows) {
  final shifts = rows.fold(0, (sum, r) => sum + r.shiftCount);
  final km = rows.fold(0, (sum, r) => sum + r.km);
  return '${rows.length}대 · 근무 ${formatNumber(shifts)}회 · '
      '${formatNumber(km)}km';
}

/// 차량 카드: 이름, km·날·근무, 기사별 km 막대와 범례, 회차.
/// 기사 색은 그 카드에서 km 많은 순으로 검정 → 회색 → 연회색.
class VehicleCard extends ConsumerWidget {
  const VehicleCard({super.key, required this.row});

  final VehicleRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentAccountProvider)?.user.id;
    final drivers = [
      for (final (index, d) in row.drivers.indexed)
        (
          name: d.driverId == me ? '대표' : d.driverName,
          km: d.km,
          colors: AppColors.barShades[index % AppColors.barShades.length],
        ),
    ];

    return AnalysisCard(
      title: row.vehicleName,
      onTap: () => context.push('/analysis/vehicles/${row.vehicleId}'),
      children: [
        BigNumberLine(
          value: formatNumber(row.km),
          unit: 'km',
          detail: '${row.workDays}일 · 근무 ${formatNumber(row.shiftCount)}회',
        ),
        if (row.km > 0) ...[
          StackedBar(
            parts: [
              for (final d in drivers)
                (label: d.name, value: d.km, colors: d.colors, hatched: false),
            ],
          ),
          BarLegend(
            items: [
              for (final d in drivers)
                if (d.km > 0)
                  (
                    text: '${d.name} ${formatNumber(d.km)}km',
                    color: d.colors.bg,
                  ),
            ],
          ),
        ],
        CardFootnote(text: '${formatNumber(row.runCount)}회차'),
      ],
    );
  }
}
