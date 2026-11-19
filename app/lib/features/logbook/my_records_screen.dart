import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/stat_row.dart';
import 'package:drivelog/features/logbook/logbook_models.dart';
import 'package:drivelog/features/logbook/logbook_repository.dart';
import 'package:drivelog/features/logbook/run_card.dart';
import 'package:drivelog/features/logbook/run_timeline.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:drivelog/features/shift/shift_repository.dart';
import 'package:drivelog/features/shift/shift_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// 내 기록(설계서 41). 지금은 진행 중인 근무의 회차 목록('오늘')만.
class MyRecordsScreen extends ConsumerWidget {
  const MyRecordsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(currentShiftProvider);
    final Widget body;
    if (shift.value case final current?) {
      body = _ShiftRecords(shiftId: current.id);
    } else if (shift.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = const Center(child: Text('진행 중인 근무가 없습니다.'));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('내 기록')),
      body: SafeArea(child: body),
    );
  }
}

class _ShiftRecords extends ConsumerWidget {
  const _ShiftRecords({required this.shiftId});

  final String shiftId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logbook = ref.watch(shiftLogbookProvider(shiftId));
    if (logbook.value case final value?) {
      return RefreshIndicator(
        onRefresh: () => ref.refresh(shiftLogbookProvider(shiftId).future),
        child: _RecordsList(logbook: value),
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

class _RecordsList extends ConsumerWidget {
  const _RecordsList({required this.logbook});

  final ShiftLogbook logbook;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = logbook.shift;
    final vehicles = ref.watch(vehiclesProvider).value ?? const <Vehicle>[];
    final vehicle = vehicles.where((v) => v.id == shift.vehicleId).firstOrNull;
    final settings = ref.watch(settingsProvider).value;
    final gapNotice = int.tryParse(settings?['run_gap_notice_minutes'] ?? '');
    final summary = ShiftSummary.count(
      runs: logbook.runs,
      stops: logbook.stops,
      cargos: logbook.cargos,
    );
    final runs = buildRuns(logbook);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Text(
          [
            DateFormat('yyyy년 M월 d일').format(shift.workDate),
            if (vehicle != null) '${vehicle.modelName} ${vehicle.name}',
            '${formatTime(shift.startedAt)} 시작',
          ].join(' · '),
          style: const TextStyle(fontSize: 14, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        const _Tabs(),
        const SizedBox(height: 16),
        StatRow(items: summary.stats),
        const SizedBox(height: 8),
        if (runs.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                '아직 회차가 없습니다.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            ),
          ),
        for (final view in runs) ...[
          RunCard(key: ValueKey(view.run.id), view: view),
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

/// 오늘 / 월별. 월별은 아직 없다.
class _Tabs extends StatelessWidget {
  const _Tabs();

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, {required bool selected}) => Expanded(
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.fill,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.textOnPrimary : AppColors.textMuted,
          ),
        ),
      ),
    );
    return Row(
      children: [
        tab('오늘', selected: true),
        const SizedBox(width: 8),
        tab('월별', selected: false),
      ],
    );
  }
}
