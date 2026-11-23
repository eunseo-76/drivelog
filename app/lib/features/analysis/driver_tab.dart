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
          AnalysisTotalLine(text: _total(rows)),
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
String _total(List<DriverRow> rows) {
  final shifts = rows.fold(0, (sum, r) => sum + r.shiftCount);
  final minutes = rows.fold(0, (sum, r) => sum + r.workMinutes);
  return '${rows.length}명 · 근무 ${formatNumber(shifts)}회 · '
      '${formatNumber(_hours(minutes))}시간';
}

/// 기사 카드: 이름, 근무 시간·날, 시간 나눔 막대, 회차·인수·인계.
class DriverCard extends ConsumerWidget {
  const DriverCard({super.key, required this.row});

  final DriverRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentAccountProvider)?.user.id;
    return AnalysisCard(
      title: row.driverId == me ? '대표 (나)' : row.driverName,
      children: [
        BigNumberLine(
          value: formatNumber(_hours(row.workMinutes)),
          unit: '시간',
          detail: _days(row),
        ),
        if (row.workMinutes > 0) StackedBar(parts: _parts(row)),
        CardFootnote(
          text:
              '${formatNumber(row.runCount)}회차 · '
              '인수·인계 ${formatNumber(row.cargoEventCount)}건',
        ),
      ],
    );
  }
}

/// "9일 · 야간 6 · 주간 3". 한 가지 근무만 했으면 "9일 · 야간".
String _days(DriverRow row) {
  final kinds = [
    if (row.nightShiftCount > 0) ('야간', row.nightShiftCount),
    if (row.dayShiftCount > 0) ('주간', row.dayShiftCount),
  ];
  return [
    '${row.workDays}일',
    if (kinds.length == 1)
      kinds.single.$1
    else
      for (final (label, count) in kinds) '$label $count',
  ].join(' · ');
}

List<BarPart> _parts(DriverRow row) => [
  (
    label: '주행',
    value: row.driveMinutes,
    colors: AppColors.timeDrive,
    hatched: false,
  ),
  (
    label: '공차',
    value: row.emptyMinutes,
    colors: AppColors.timeEmpty,
    hatched: true,
  ),
  (
    label: '체류',
    value: row.stayMinutes,
    colors: AppColors.timeStay,
    hatched: false,
  ),
  (
    label: '대기',
    value: row.baseWaitMinutes,
    colors: AppColors.timeBaseWait,
    hatched: false,
  ),
];
