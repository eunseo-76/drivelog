import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/features/logbook/logbook_models.dart';
import 'package:drivelog/features/logbook/logbook_repository.dart';
import 'package:drivelog/features/logbook/shift_runs_view.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// 내 기록(설계서 41). 오늘(진행 중이거나 가장 최근 근무) / 월별.
class MyRecordsScreen extends StatefulWidget {
  const MyRecordsScreen({super.key});

  @override
  State<MyRecordsScreen> createState() => _MyRecordsScreenState();
}

class _MyRecordsScreenState extends State<MyRecordsScreen> {
  bool _monthly = false;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('내 기록')),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: _Tabs(
                monthly: _monthly,
                onChanged: (monthly) => setState(() => _monthly = monthly),
              ),
            ),
            Expanded(
              child: _monthly
                  ? _MonthList(
                      month: _month,
                      onMonthChanged: (month) => setState(() => _month = month),
                    )
                  : const _Today(),
            ),
          ],
        ),
      ),
    );
  }
}

/// 오늘 탭: 진행 중인 근무, 없으면 가장 최근 근무.
class _Today extends ConsumerWidget {
  const _Today();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(todayShiftProvider);
    if (shift.value case final today?) {
      return ShiftRunsView(shiftId: today.id);
    }
    if (shift.hasError) {
      return Center(
        child: TextButton(
          onPressed: () => ref.invalidate(todayShiftProvider),
          child: const Text('기록을 불러오지 못했습니다. 다시 시도'),
        ),
      );
    }
    if (shift.hasValue) {
      return const Center(child: Text('아직 근무 기록이 없습니다.'));
    }
    return const Center(child: CircularProgressIndicator());
  }
}

/// 월별 탭: ‹ 2026년 11월 › 과 그 달의 근무 목록.
class _MonthList extends ConsumerWidget {
  const _MonthList({required this.month, required this.onMonthChanged});

  final DateTime month;
  final ValueChanged<DateTime> onMonthChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = '${month.year}-${month.month.toString().padLeft(2, '0')}';
    final shifts = ref.watch(monthShiftsProvider(key));
    final now = DateTime.now();
    final isThisMonth = month.year == now.year && month.month == now.month;

    final Widget list;
    if (shifts.value case final items?) {
      list = items.isEmpty
          ? const Center(
              child: Text(
                '이 달의 근무가 없습니다.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              itemCount: items.length,
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: AppColors.divider),
              itemBuilder: (context, index) => _ShiftRow(item: items[index]),
            );
    } else if (shifts.hasError) {
      list = Center(
        child: TextButton(
          onPressed: () => ref.invalidate(monthShiftsProvider(key)),
          child: const Text('목록을 불러오지 못했습니다. 다시 시도'),
        ),
      );
    } else {
      list = const Center(child: CircularProgressIndicator());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              onPressed: () =>
                  onMonthChanged(DateTime(month.year, month.month - 1)),
              icon: const Icon(Icons.chevron_left),
            ),
            Text(
              '${month.year}년 ${month.month}월',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            IconButton(
              onPressed: isThisMonth
                  ? null
                  : () => onMonthChanged(DateTime(month.year, month.month + 1)),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Expanded(child: list),
      ],
    );
  }
}

/// 월별 목록의 근무 한 줄.
class _ShiftRow extends ConsumerWidget {
  const _ShiftRow({required this.item});

  final ShiftListItem item;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = item.shift;
    final vehicles = ref.watch(vehiclesProvider).value ?? const <Vehicle>[];
    final vehicle = vehicles.where((v) => v.id == shift.vehicleId).firstOrNull;
    final date = shift.workDate;
    final title = [
      '${date.month}/${date.day} (${_weekdays[date.weekday - 1]}) '
          '${shiftTypeLabel(shift.shiftType)}',
      if (vehicle != null) '${vehicle.modelName} ${vehicle.name}',
    ].join(' · ');
    final detail = shift.endedAt == null
        ? '진행 중'
        : '${item.runCount}회차 · 인수·인계 ${item.cargoEventCount}건';

    return InkWell(
      onTap: () => context.push('/logbook/${shift.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

/// 오늘 / 월별
class _Tabs extends StatelessWidget {
  const _Tabs({required this.monthly, required this.onChanged});

  final bool monthly;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, {required bool selected, required bool value}) =>
        Expanded(
          child: Material(
            color: selected ? AppColors.primary : AppColors.fill,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onChanged(value),
              child: SizedBox(
                height: 40,
                child: Center(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? AppColors.textOnPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
    return Row(
      children: [
        tab('오늘', selected: !monthly, value: false),
        const SizedBox(width: 8),
        tab('월별', selected: monthly, value: true),
      ],
    );
  }
}
