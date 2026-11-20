import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/stat_row.dart';
import 'package:drivelog/features/logbook/logbook_models.dart';
import 'package:drivelog/features/logbook/logbook_repository.dart';
import 'package:drivelog/features/logbook/run_card.dart';
import 'package:drivelog/features/logbook/run_timeline.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:drivelog/features/shift/shift_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// 근무 하나의 회차 목록: 날짜·차·시작, 숫자 칸, 회차 카드. 아래로 당기면 새로 받는다.
class ShiftRunsView extends ConsumerWidget {
  const ShiftRunsView({super.key, required this.shiftId});

  final String shiftId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logbook = ref.watch(shiftLogbookProvider(shiftId));
    if (logbook.value case final value?) {
      return RefreshIndicator(
        onRefresh: () => ref.refresh(shiftLogbookProvider(shiftId).future),
        child: _RunsList(logbook: value),
      );
    }
    if (logbook.hasError) {
      return Center(
        child: TextButton(
          onPressed: () => ref.invalidate(shiftLogbookProvider(shiftId)),
          child: const Text('기록을 불러오지 못했습니다. 다시 시도'),
        ),
      );
    }
    return const Center(child: CircularProgressIndicator());
  }
}

class _RunsList extends ConsumerWidget {
  const _RunsList({required this.logbook});

  final ShiftLogbook logbook;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = logbook.shift;
    final vehicles = ref.watch(allVehiclesProvider).value ?? const <Vehicle>[];
    final vehicle = vehicles.where((v) => v.id == shift.vehicleId).firstOrNull;
    final summary = ShiftSummary.count(
      runs: logbook.runs,
      stops: logbook.stops,
      cargos: logbook.cargos,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Text(
          [
            '${DateFormat('yyyy년 M월 d일').format(shift.workDate)} '
                '${shift.shiftType == 'day' ? '주간' : '야간'}',
            if (vehicle != null) '${vehicle.modelName} ${vehicle.name}',
            '${formatTime(shift.startedAt)} 시작',
          ].join(' · '),
          style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        StatRow(items: summary.stats),
        const SizedBox(height: 8),
        RunCards(
          logbook: logbook,
          onTap: (view) =>
              context.push('/logbook/${shift.id}/runs/${view.run.id}'),
        ),
      ],
    );
  }
}

/// 회차 카드들. 다음 회차까지 오래 비면 간격 줄, 아니면 구분선.
class RunCards extends ConsumerWidget {
  const RunCards({super.key, required this.logbook, required this.onTap});

  final ShiftLogbook logbook;
  final void Function(RunView view) onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    final gapNotice = int.tryParse(settings?['run_gap_notice_minutes'] ?? '');
    final runs = buildRuns(logbook);
    if (runs.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: Text(
            '아직 회차가 없습니다.',
            style: TextStyle(color: AppColors.textMuted),
          ),
        ),
      );
    }
    return Column(
      children: [
        for (final view in runs) ...[
          RunCard(
            key: ValueKey(view.run.id),
            view: view,
            onTap: () => onTap(view),
          ),
          if (_gapMinutes(view) case final gap?
              when gapNotice != null && gap >= gapNotice)
            RunGap(minutes: gap)
          else
            const Divider(height: 1, color: AppColors.divider),
        ],
      ],
    );
  }
}

/// 이 회차가 끝나고 다음 회차가 시작하기까지 분. 없으면 null.
int? _gapMinutes(RunView view) {
  final endedAt = view.run.endedAt;
  final next = view.nextStartedAt;
  if (endedAt == null || next == null) return null;
  return minutesBetween(endedAt, next);
}
