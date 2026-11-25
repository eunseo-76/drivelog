import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/customer_chip.dart';
import 'package:drivelog/features/auth/accounts_provider.dart';
import 'package:drivelog/features/cargo/cargo_models.dart';
import 'package:drivelog/features/cargo/loaded_cargo_tile.dart';
import 'package:drivelog/features/manage/owner_runs_screen.dart';
import 'package:drivelog/features/manage/status_models.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

const _maxLoadedLines = 3;

/// 현황의 차 한 대. 근무 중이면 카드, 아니면 회색 한 줄. 누르면 그 근무의 회차 목록.
class VehicleStatusCard extends ConsumerWidget {
  const VehicleStatusCard({
    super.key,
    required this.status,
    required this.asOf,
  });

  final VehicleStatus status;
  final DateTime asOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicles = ref.watch(allVehiclesProvider).value ?? const <Vehicle>[];
    final vehicle = vehicles.where((v) => v.id == status.vehicleId).firstOrNull;
    final name = vehicle == null ? '' : '${vehicle.modelName} ${vehicle.name}';
    final shift = status.shift ?? status.lastShift;

    VoidCallback? open;
    if (shift != null) {
      open = () => context.push(
        ownerRunsLocation((
          vehicleId: status.vehicleId,
          driverId: null,
        ), shiftId: shift.shift.id),
      );
    }

    if (status.shift case final current?) {
      return _DrivingCard(
        name: name,
        current: current,
        status: status,
        asOf: asOf,
        onTap: open!,
      );
    }
    return _IdleRow(name: name, last: status.lastShift, onTap: open);
  }
}

/// 근무 중인 차: 이름·기사, 지금 위치, 실린 물건, 요약 줄.
class _DrivingCard extends ConsumerWidget {
  const _DrivingCard({
    required this.name,
    required this.current,
    required this.status,
    required this.asOf,
    required this.onTap,
  });

  final String name;
  final StatusShift current;
  final VehicleStatus status;
  final DateTime asOf;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentAccountProvider)?.user.id;
    final driver = current.shift.driverId == me ? '대표 (나)' : current.driverName;
    final loaded = status.loaded;
    final recordedAt = status.lastRecordedAt;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 132),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.background,
          border: Border.all(color: AppColors.fillStrong),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    driver,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                _WhereNow(status: status, asOf: asOf),
              ],
            ),
            for (final cargo in loaded.take(_maxLoadedLines)) ...[
              const SizedBox(height: 6),
              _LoadedLine(cargo: cargo),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    [
                      '실린 물건 ${loaded.length}건',
                      '${status.runCount}회차',
                      if (recordedAt != null)
                        '${minutesBetween(recordedAt, asOf)}분 전 기록',
                    ].join(' · '),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                const Text(
                  '자세히 ›',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 지금 위치: 거래처에 머무는 중이면 "TLB 5분", 떠났으면 "아름에서 출발".
class _WhereNow extends ConsumerWidget {
  const _WhereNow({required this.status, required this.asOf});

  final VehicleStatus status;
  final DateTime asOf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stop = status.lastStop;
    if (stop == null) return const SizedBox.shrink();
    final places = ref.watch(allPlacesProvider).value ?? const <Place>[];
    final place =
        places.where((p) => p.id == stop.placeId).firstOrNull?.label ?? '';
    final text = stop.departedAt == null
        ? '$place ${minutesBetween(stop.arrivedAt, asOf)}분'
        : '$place에서 출발';
    return Text(
      text,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
    );
  }
}

/// 실린 물건 한 줄: 고객사 칩 + 품목·수량.
class _LoadedLine extends ConsumerWidget {
  const _LoadedLine({required this.cargo});

  final Cargo cargo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customers =
        ref.watch(allCustomersProvider).value ?? const <Customer>[];
    final itemTypes =
        ref.watch(allItemTypesProvider).value ?? const <ItemType>[];
    final processes =
        ref.watch(allProcessesProvider).value ?? const <Process>[];
    final customer = customers
        .where((c) => c.id == cargo.customerId)
        .firstOrNull;
    final itemType = itemTypes
        .where((i) => i.id == cargo.itemTypeId)
        .firstOrNull;
    final process = processes.where((p) => p.id == cargo.processId).firstOrNull;

    return Row(
      children: [
        CustomerChip(
          label: customer?.shortName ?? '',
          color: customer?.color ?? '',
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            cargoTitle(cargo, itemType, process),
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}

/// 근무 없는 차: 회색 한 줄 "탑차 3호 근무 없음 · 김기사 주간 19:54 종료 ›".
class _IdleRow extends StatelessWidget {
  const _IdleRow({required this.name, required this.last, this.onTap});

  final String name;
  final StatusShift? last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final endedAt = last?.shift.endedAt;
    final detail = last == null
        ? '근무 없음'
        : [
            '근무 없음 · ${last!.driverName}',
            shiftTypeLabel(last!.shift.shiftType),
            if (endedAt != null) '${formatTime(endedAt)} 종료',
          ].join(' ');
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.fill,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Text(
              name,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textBody,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                detail,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            if (onTap != null)
              const Text(
                '›',
                style: TextStyle(fontSize: 16, color: AppColors.textMuted),
              ),
          ],
        ),
      ),
    );
  }
}
