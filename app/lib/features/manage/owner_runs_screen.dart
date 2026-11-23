import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/stat_row.dart';
import 'package:drivelog/features/logbook/logbook_models.dart';
import 'package:drivelog/features/logbook/logbook_repository.dart';
import 'package:drivelog/features/logbook/shift_runs_view.dart';
import 'package:drivelog/features/manage/manage_repository.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:drivelog/features/shift/shift_models.dart';
import 'package:drivelog/features/shift/shift_summary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// 대표 회차 목록 주소. shiftId가 없으면 화면이 조건의 가장 최근 근무를 찾는다.
String ownerRunsLocation(ShiftFilter filter, {String? shiftId}) => Uri(
  path: '/manage/logbook',
  queryParameters: {
    'shift': ?shiftId,
    'vehicle': ?filter.vehicleId,
    'driver': ?filter.driverId,
  },
).toString();

/// 대표 회차 목록(설계서 35). 위쪽은 고정, 회차 카드만 스크롤.
class OwnerRunsScreen extends ConsumerWidget {
  const OwnerRunsScreen({super.key, required this.filter, this.shiftId});

  final ShiftFilter filter;
  final String? shiftId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Widget body;
    if (shiftId case final id?) {
      body = _ShiftBody(shiftId: id, filter: filter);
    } else {
      body = switch (ref.watch(latestShiftProvider(filter))) {
        AsyncData(value: final shift?) => _ShiftBody(
          shiftId: shift.id,
          filter: filter,
        ),
        AsyncData() => _Empty(filter: filter),
        AsyncError() => _Retry(
          onTap: () => ref.invalidate(latestShiftProvider(filter)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      };
    }
    return Scaffold(body: SafeArea(child: body));
  }
}

class _ShiftBody extends ConsumerWidget {
  const _ShiftBody({required this.shiftId, required this.filter});

  final String shiftId;
  final ShiftFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logbook = ref.watch(shiftLogbookProvider(shiftId));
    final value = logbook.value;
    return Column(
      children: [
        _Header(
          filter: filter,
          shift: value?.shift,
          stats: value == null ? null : _stats(value),
        ),
        Expanded(
          child: switch (logbook) {
            AsyncData(:final value) => RefreshIndicator(
              onRefresh: () =>
                  ref.refresh(shiftLogbookProvider(shiftId).future),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                children: [
                  RunCards(
                    logbook: value,
                    onTap: (view) =>
                        context.push('/logbook/$shiftId/runs/${view.run.id}'),
                  ),
                ],
              ),
            ),
            AsyncError() => _Retry(
              onTap: () => ref.invalidate(shiftLogbookProvider(shiftId)),
            ),
            _ => const Center(child: CircularProgressIndicator()),
          },
        ),
      ],
    );
  }
}

/// 숫자 칸: 회차, 인수·인계, 제품 LOT.
List<StatItem> _stats(ShiftLogbook logbook) {
  final summary = ShiftSummary.count(
    runs: logbook.runs,
    stops: logbook.stops,
    cargos: logbook.cargos,
  );
  return [
    (value: formatNumber(summary.runs), label: '회차'),
    (value: formatNumber(summary.cargoEvents), label: '인수·인계'),
    (value: formatNumber(summary.productLots), label: '제품 LOT'),
  ];
}

/// ‹ 근무 ›, 차량▼·기사▼, 숫자 칸. 아래 테두리.
class _Header extends StatelessWidget {
  const _Header({required this.filter, this.shift, this.stats});

  final ShiftFilter filter;
  final Shift? shift;
  final List<StatItem>? stats;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Column(
        children: [
          if (shift case final shift?) ...[
            _ShiftPager(shift: shift, filter: filter),
            const SizedBox(height: 6),
          ],
          _Filters(filter: filter, shift: shift),
          if (stats case final stats?) ...[
            const SizedBox(height: 10),
            StatRow(items: stats, size: StatSize.small),
          ],
        ],
      ),
    );
  }
}

/// ‹ 2026년 10월 15일 야간 / 19:52 시작 ›. 앞뒤 근무가 없으면 그쪽 화살표는 흐리게.
class _ShiftPager extends ConsumerWidget {
  const _ShiftPager({required this.shift, required this.filter});

  final Shift shift;
  final ShiftFilter filter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adjacent = ref
        .watch(adjacentShiftsProvider((shiftId: shift.id, filter: filter)))
        .value;
    VoidCallback? goTo(String? id) => id == null
        ? null
        : () => context.replace(ownerRunsLocation(filter, shiftId: id));

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _Arrow(text: '‹', onTap: goTo(adjacent?.previous)),
        Column(
          children: [
            Text(
              '${DateFormat('yyyy년 M월 d일').format(shift.workDate)} '
              '${shiftTypeLabel(shift.shiftType)}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            Text(
              '${formatTime(shift.startedAt)} 시작',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        _Arrow(text: '›', onTap: goTo(adjacent?.next)),
      ],
    );
  }
}

/// 44×44 글자 화살표. 물결 없음.
class _Arrow extends StatelessWidget {
  const _Arrow({required this.text, required this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 20,
              color: onTap == null ? AppColors.border : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

/// 차량▼ · 기사▼. 고른 뒤 지금 근무가 맞으면 그대로, 아니면 그 조건의 최근 근무.
class _Filters extends ConsumerWidget {
  const _Filters({required this.filter, this.shift});

  final ShiftFilter filter;
  final Shift? shift;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicles = ref.watch(allVehiclesProvider).value ?? const <Vehicle>[];
    final drivers = ref.watch(driversProvider).value ?? const <Driver>[];

    return Row(
      children: [
        Expanded(
          child: _FilterDropdown(
            label: '차량',
            selected: filter.vehicleId,
            options: [
              (id: null, label: '전체'),
              for (final v in vehicles)
                (id: v.id, label: '${v.modelName} ${v.name}'),
            ],
            onSelected: (id) =>
                _apply(context, (vehicleId: id, driverId: filter.driverId)),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _FilterDropdown(
            label: '기사',
            selected: filter.driverId,
            options: [
              (id: null, label: '전체'),
              for (final d in drivers) (id: d.id, label: d.name),
            ],
            onSelected: (id) =>
                _apply(context, (vehicleId: filter.vehicleId, driverId: id)),
          ),
        ),
      ],
    );
  }

  void _apply(BuildContext context, ShiftFilter next) {
    final current = shift;
    final keep = current != null && _matches(current, next);
    context.replace(ownerRunsLocation(next, shiftId: keep ? current.id : null));
  }
}

bool _matches(Shift shift, ShiftFilter filter) =>
    (filter.vehicleId == null || filter.vehicleId == shift.vehicleId) &&
    (filter.driverId == null || filter.driverId == shift.driverId);

/// 고를 것 하나. id가 null이면 전체.
typedef _Option = ({String? id, String label});

/// 차량▼ · 기사▼ 상자. 누르면 바로 아래에 같은 너비의 목록이 펼쳐진다.
class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final List<_Option> options;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final current = options.where((o) => o.id == selected).firstOrNull;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return MenuAnchor(
          alignmentOffset: const Offset(0, 4),
          style: MenuStyle(
            backgroundColor: const WidgetStatePropertyAll(AppColors.background),
            elevation: const WidgetStatePropertyAll(0),
            padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            minimumSize: WidgetStatePropertyAll(Size(width, 0)),
            maximumSize: WidgetStatePropertyAll(Size(width, double.infinity)),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: AppColors.borderSoft),
              ),
            ),
          ),
          menuChildren: [
            for (final option in options)
              MenuItemButton(
                onPressed: () => onSelected(option.id),
                style: ButtonStyle(
                  minimumSize: WidgetStatePropertyAll(Size(width, 44)),
                  padding: const WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 12),
                  ),
                  overlayColor: const WidgetStatePropertyAll(
                    Colors.transparent,
                  ),
                ),
                child: Text(
                  option.label,
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                    fontWeight: option.id == selected
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
              ),
          ],
          builder: (context, controller, _) => _FilterBox(
            label: label,
            value: current?.label ?? '전체',
            onTap: () =>
                controller.isOpen ? controller.close() : controller.open(),
          ),
        );
      },
    );
  }
}

/// 테두리 상자: 작은 이름 + 굵은 값 + ▼.
class _FilterBox extends StatelessWidget {
  const _FilterBox({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                value,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Text(
              '▼',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// 조건에 맞는 근무가 없을 때. 조건은 바꿀 수 있게 위쪽은 남긴다.
class _Empty extends StatelessWidget {
  const _Empty({required this.filter});

  final ShiftFilter filter;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Header(filter: filter),
        const Expanded(
          child: Center(
            child: Text(
              '근무가 없습니다.',
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
        ),
      ],
    );
  }
}

class _Retry extends StatelessWidget {
  const _Retry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: onTap,
        child: const Text('기록을 불러오지 못했습니다. 다시 시도'),
      ),
    );
  }
}
