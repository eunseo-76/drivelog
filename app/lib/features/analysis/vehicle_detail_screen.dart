import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/features/analysis/analysis_card.dart';
import 'package:drivelog/features/analysis/analysis_detail_header.dart';
import 'package:drivelog/features/analysis/analysis_filter.dart';
import 'package:drivelog/features/analysis/analysis_repository.dart';
import 'package:drivelog/features/analysis/analysis_tab_body.dart';
import 'package:drivelog/features/analysis/daily_chart_section.dart';
import 'package:drivelog/features/analysis/odometer_table.dart';
import 'package:drivelog/features/analysis/time_breakdown_list.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/manage/owner_runs_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 차량 상세(설계서 22). 기간은 분석 화면에서 고른 그대로. 기록부 줄을 누르면 그 근무의 회차 목록.
class VehicleDetailScreen extends ConsumerWidget {
  const VehicleDetailScreen({super.key, required this.vehicleId});

  final String vehicleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(analysisFilterProvider);
    final provider = vehicleDetailProvider((
      vehicleId: vehicleId,
      filter: filter,
    ));
    final detail = ref.watch(provider).value;
    final me = ref.watch(currentAccountProvider)?.user.id;
    String name(String id, String name) => id == me ? '대표' : name;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnalysisDetailHeader(
              title: detail?.row.vehicleName ?? '',
              showVehicle: false,
            ),
            Expanded(
              child: AnalysisTabBody(
                provider: provider,
                builder: (detail) {
                  final row = detail.row;
                  final ended = detail.logbook.where((l) => l.km != null);
                  final perShift = ended.isEmpty
                      ? 0
                      : (row.km / ended.length).round();
                  return [
                    DetailHeadline(
                      label: '계기판 운행 거리',
                      value: formatNumber(row.km),
                      unit: 'km',
                      side:
                          '${row.workDays}일 · 근무 ${row.shiftCount}회\n'
                          '근무당 ${formatNumber(perShift)}km · '
                          '회차 ${formatNumber(row.runCount)}',
                    ),
                    const SizedBox(height: 18),
                    DailyChartSection(
                      title: '날짜별 km',
                      period: filter.period,
                      color: AppColors.timeDrive.bg,
                      series: [(label: 'km', values: detail.dailyKm)],
                    ),
                    const SizedBox(height: 18),
                    _DriverLines(
                      drivers: [
                        for (final d in row.drivers)
                          (
                            name: name(d.driverId, d.driverName),
                            shiftCount: d.shiftCount,
                            km: d.km,
                          ),
                      ],
                    ),
                    const SizedBox(height: 26),
                    AnalysisSectionTitle(
                      text: '근무 시간 ${formatDuration(detail.workMinutes)}',
                    ),
                    const SizedBox(height: 12),
                    TimeBreakdownList(minutes: detail.time),
                    const SizedBox(height: 26),
                    OdometerTable(
                      lines: detail.logbook,
                      onTap: (line) => context.push(
                        ownerRunsLocation((
                          vehicleId: vehicleId,
                          driverId: null,
                        ), shiftId: line.shiftId),
                      ),
                    ),
                  ];
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 기사별 줄: "● 김기사 7회 · 303km". 점 색은 km 많은 순으로 검정 → 회색.
class _DriverLines extends StatelessWidget {
  const _DriverLines({required this.drivers});

  final List<({String name, int shiftCount, int km})> drivers;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, d) in drivers.indexed) ...[
          if (index > 0) const SizedBox(height: 6),
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppColors
                      .barShades[index % AppColors.barShades.length]
                      .bg,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.borderSoft),
                ),
              ),
              const SizedBox(width: 6),
              Text.rich(
                TextSpan(
                  text: d.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                  children: [
                    TextSpan(
                      text:
                          ' ${d.shiftCount}회 · '
                          '${formatNumber(d.km)}km',
                      style: const TextStyle(
                        fontWeight: FontWeight.w400,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
