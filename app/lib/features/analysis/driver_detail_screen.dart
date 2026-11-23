import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/features/analysis/analysis_card.dart';
import 'package:drivelog/features/analysis/analysis_detail_header.dart';
import 'package:drivelog/features/analysis/analysis_filter.dart';
import 'package:drivelog/features/analysis/analysis_models.dart';
import 'package:drivelog/features/analysis/analysis_repository.dart';
import 'package:drivelog/features/analysis/analysis_tab_body.dart';
import 'package:drivelog/features/analysis/daily_chart_section.dart';
import 'package:drivelog/features/analysis/shift_list.dart';
import 'package:drivelog/features/analysis/time_breakdown_list.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/manage/owner_runs_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 기사 상세(설계서 21). 기간·차량은 분석 화면에서 고른 그대로. 근무를 누르면 그 근무의 회차 목록.
class DriverDetailScreen extends ConsumerWidget {
  const DriverDetailScreen({super.key, required this.driverId});

  final String driverId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(analysisFilterProvider);
    final provider = driverDetailProvider((driverId: driverId, filter: filter));
    final detail = ref.watch(provider).value;
    final me = ref.watch(currentAccountProvider)?.user.id;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnalysisDetailHeader(
              title: driverId == me ? '대표 (나)' : detail?.row.driverName ?? '',
            ),
            Expanded(
              child: AnalysisTabBody(
                provider: provider,
                builder: (detail) => [
                  _WorkHours(
                    row: detail.row,
                    endedShifts: detail.shifts
                        .where((s) => s.endedAt != null)
                        .length,
                  ),
                  const SizedBox(height: 12),
                  TimeBreakdownList(minutes: detail.row.time),
                  const SizedBox(height: 26),
                  StatStrip(
                    items: [
                      (value: '${detail.row.workDays}일', label: '근무'),
                      (value: formatNumber(detail.row.runCount), label: '회차'),
                      (
                        value: '${formatNumber(detail.row.cargoEventCount)}건',
                        label: '인수·인계',
                      ),
                      (value: '${formatNumber(detail.km)}km', label: '운행'),
                    ],
                  ),
                  const SizedBox(height: 26),
                  DailyChartSection(
                    title: '날짜별',
                    period: filter.period,
                    color: AppColors.timeDrive.bg,
                    series: [
                      (
                        label: '회차',
                        values: {
                          for (final d in detail.daily) d.date: d.runCount,
                        },
                      ),
                      (
                        label: '인수·인계',
                        values: {
                          for (final d in detail.daily)
                            d.date: d.cargoEventCount,
                        },
                      ),
                      (
                        label: 'km',
                        values: {for (final d in detail.daily) d.date: d.km},
                      ),
                    ],
                  ),
                  const SizedBox(height: 26),
                  ShiftList(
                    shifts: detail.shifts,
                    onTap: (line) => context.push(
                      ownerRunsLocation((
                        vehicleId: null,
                        driverId: driverId,
                      ), shiftId: line.id),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "근무 시간 99시간" | "9일 근무 · 모두 야간 / 근무당 11시간". 근무당은 끝난 근무로 나눈다.
class _WorkHours extends StatelessWidget {
  const _WorkHours({required this.row, required this.endedShifts});

  final DriverRow row;
  final int endedShifts;

  @override
  Widget build(BuildContext context) {
    final kinds = switch ((row.nightShiftCount, row.dayShiftCount)) {
      (_, 0) => '모두 야간',
      (0, _) => '모두 주간',
      (final night, final day) => '야간 $night · 주간 $day',
    };
    final perShift = endedShifts == 0
        ? 0
        : (row.workMinutes / 60 / endedShifts).round();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '근무 시간',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              Text.rich(
                TextSpan(
                  text: formatNumber((row.workMinutes / 60).round()),
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    height: 1.2,
                  ),
                  children: const [
                    TextSpan(
                      text: '시간',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Text(
          '${row.workDays}일 근무 · $kinds\n근무당 $perShift시간',
          textAlign: TextAlign.right,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
            height: 1.6,
          ),
        ),
      ],
    );
  }
}
