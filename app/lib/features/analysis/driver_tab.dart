import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/features/analysis/analysis_filter.dart';
import 'package:drivelog/features/analysis/analysis_models.dart';
import 'package:drivelog/features/analysis/analysis_repository.dart';
import 'package:drivelog/features/analysis/analysis_tab_body.dart';
import 'package:drivelog/features/analysis/time_breakdown_bar.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 분석 · 기사 탭(설계서 16): 맨 위 합계 한 줄, 기사 카드. 근무 시간 많은 순.
class DriverTab extends ConsumerWidget {
  const DriverTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(analysisFilterProvider);
    return AnalysisTabBody(
      provider: driverAnalysisProvider(filter),
      builder: (rows) => [
        if (rows.isEmpty)
          const AnalysisEmpty()
        else ...[
          _TotalLine(rows: rows),
          for (final row in rows) ...[
            const SizedBox(height: 10),
            DriverCard(row: row),
          ],
        ],
      ],
    );
  }
}

/// 분을 시간으로 반올림.
int _hours(int minutes) => (minutes / 60).round();

/// "4명 · 근무 32회 · 327시간".
class _TotalLine extends StatelessWidget {
  const _TotalLine({required this.rows});

  final List<DriverRow> rows;

  @override
  Widget build(BuildContext context) {
    final shifts = rows.fold(0, (sum, r) => sum + r.shiftCount);
    final minutes = rows.fold(0, (sum, r) => sum + r.workMinutes);
    return Text(
      '${rows.length}명 · 근무 ${formatNumber(shifts)}회 · '
      '${formatNumber(_hours(minutes))}시간',
      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
    );
  }
}

/// 기사 카드: 이름, 근무 시간·날, 시간 나눔 막대, 회차·인수·인계.
class DriverCard extends ConsumerWidget {
  const DriverCard({super.key, required this.row});

  final DriverRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentAccountProvider)?.user.id;
    final name = row.driverId == me ? '대표 (나)' : row.driverName;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.fillStrong),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            name,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          _HoursLine(row: row),
          if (row.workMinutes > 0) ...[
            const SizedBox(height: 10),
            TimeBreakdownBar(parts: _parts(row)),
          ],
          const SizedBox(height: 10),
          Text(
            '${formatNumber(row.runCount)}회차 · '
            '인수·인계 ${formatNumber(row.cargoEventCount)}건',
            style: const TextStyle(fontSize: 13, color: AppColors.textBody),
          ),
        ],
      ),
    );
  }
}

List<TimePart> _parts(DriverRow row) => [
  (
    label: '주행',
    minutes: row.driveMinutes,
    colors: AppColors.timeDrive,
    hatched: false,
  ),
  (
    label: '공차',
    minutes: row.emptyMinutes,
    colors: AppColors.timeEmpty,
    hatched: true,
  ),
  (
    label: '체류',
    minutes: row.stayMinutes,
    colors: AppColors.timeStay,
    hatched: false,
  ),
  (
    label: '대기',
    minutes: row.baseWaitMinutes,
    colors: AppColors.timeBaseWait,
    hatched: false,
  ),
];

/// "99시간  9일 · 야간 6 · 주간 3". 한 가지 근무만 했으면 "9일 · 야간".
class _HoursLine extends StatelessWidget {
  const _HoursLine({required this.row});

  final DriverRow row;

  @override
  Widget build(BuildContext context) {
    final kinds = [
      if (row.nightShiftCount > 0) ('야간', row.nightShiftCount),
      if (row.dayShiftCount > 0) ('주간', row.dayShiftCount),
    ];
    final detail = [
      '${row.workDays}일',
      if (kinds.length == 1)
        kinds.single.$1
      else
        for (final (label, count) in kinds) '$label $count',
    ].join(' · ');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text.rich(
          TextSpan(
            text: formatNumber(_hours(row.workMinutes)),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              height: 1,
            ),
            children: const [
              TextSpan(
                text: '시간',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          detail,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
