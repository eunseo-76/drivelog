import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/customer_chip.dart';
import 'package:drivelog/core/widgets/kind_tag.dart';
import 'package:drivelog/core/widgets/warning_tag.dart';
import 'package:drivelog/features/cargo/cargo_models.dart';
import 'package:drivelog/features/cargo/loaded_cargo_tile.dart';
import 'package:drivelog/features/logbook/logbook_repository.dart';
import 'package:drivelog/features/logbook/run_timeline.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:drivelog/features/shift/shift_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 회차 상세(설계서 10). 정차별 시간표와 인수·인계, 구간의 주행 시간.
class RunDetailScreen extends ConsumerWidget {
  const RunDetailScreen({
    super.key,
    required this.shiftId,
    required this.runId,
  });

  final String shiftId;
  final String runId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logbook = ref.watch(shiftLogbookProvider(shiftId));
    final view = logbook.value == null
        ? null
        : buildRuns(logbook.value!).where((v) => v.run.id == runId).firstOrNull;

    final Widget body;
    if (view != null) {
      body = _RunDetail(view: view);
    } else if (logbook.hasError || logbook.hasValue) {
      body = const Center(child: Text('회차를 찾지 못했습니다.'));
    } else {
      body = const Center(child: CircularProgressIndicator());
    }
    return Scaffold(
      appBar: AppBar(title: Text(view == null ? '회차' : '${view.number}회차')),
      body: SafeArea(child: body),
    );
  }
}

class _RunDetail extends StatelessWidget {
  const _RunDetail({required this.view});

  final RunView view;

  @override
  Widget build(BuildContext context) {
    final run = view.run;
    final endedAt = run.endedAt;
    final summary = endedAt == null
        ? '${formatTime(run.startedAt)}– · 진행 중'
        : [
            '${formatTime(run.startedAt)}–${formatTime(endedAt)}',
            '${minutesBetween(run.startedAt, endedAt)}분',
            '주행 ${view.driveMinutes}분 (공차 ${view.emptyMinutes}분)',
            '체류 ${view.stayMinutes}분',
          ].join(' · ');
    final stops = view.stops;

    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            summary,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (view.records.isNotEmpty) ...[
          _CargoSummary(view: view),
          const SizedBox(height: 20),
        ],
        for (final (index, stop) in stops.indexed) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _StopRow(
              stop: stop,
              view: view,
              role: stop == view.start
                  ? '출발'
                  : stop == view.end
                  ? '도착'
                  : null,
            ),
          ),
          if (index + 1 < stops.length)
            if (view.legs.where((leg) => leg.from == stop).firstOrNull
                case final leg?)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _LegRow(leg: leg),
              ),
        ],
      ],
    );
  }
}

/// 이 회차의 인수·인계 n건: 물건마다 인수 → 인계 장소와 시각.
class _CargoSummary extends ConsumerWidget {
  const _CargoSummary({required this.view});

  final RunView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final places = ref.watch(allPlacesProvider).value ?? const <Place>[];
    final stopPlace = {for (final stop in view.stops) stop.id: stop.placeId};
    String placeOf(CargoEvent event) {
      final placeId = stopPlace[event.stopId];
      return places.where((p) => p.id == placeId).firstOrNull?.label ?? '';
    }

    return ColoredBox(
      color: AppColors.fill,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '이 회차의 인수·인계 ${view.records.length}건',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
            for (final cargo in view.cargos) ...[
              const SizedBox(height: 10),
              _CargoLine(cargo: cargo),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final (index, record)
                      in view.records
                          .where((r) => r.cargo.id == cargo.id)
                          .indexed) ...[
                    if (index > 0)
                      const Text(
                        '→',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    KindTag(kind: record.event.kind),
                    Text(
                      '${placeOf(record.event)} '
                      '${formatTime(record.event.recordedAt)}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 고객사 칩 + 물건 제목 + (의뢰처)
class _CargoLine extends ConsumerWidget {
  const _CargoLine({required this.cargo, this.event});

  final Cargo cargo;

  /// 있으면 이 기록의 양으로 제목을 쓴다(일부 인계 등)
  final CargoEvent? event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final places = ref.watch(allPlacesProvider).value ?? const <Place>[];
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
    final requester = places
        .where((p) => p.id == cargo.requesterId)
        .firstOrNull
        ?.label;
    final event = this.event;
    final title = event == null
        ? cargoTitle(cargo, itemType, process, showRemaining: false)
        : recordTitle(cargo, event, itemType, process);

    return Row(
      children: [
        CustomerChip(
          label: customer?.shortName ?? '',
          color: customer?.color ?? '',
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (requester != null) ...[
          const SizedBox(width: 4),
          Text(
            '($requester)',
            style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
        ],
      ],
    );
  }
}

/// 시간표의 정차 한 줄: 시각, 장소, 체류(또는 출발·도착), 그곳의 인수·인계.
class _StopRow extends ConsumerWidget {
  const _StopRow({required this.stop, required this.view, this.role});

  final Stop stop;
  final RunView view;

  /// 처음 기지는 '출발', 끝 기지는 '도착'. 가운데 정차는 null
  final String? role;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final places = ref.watch(allPlacesProvider).value ?? const <Place>[];
    final place = places.where((p) => p.id == stop.placeId).firstOrNull;
    final departedAt = stop.departedAt;
    final List<String> times;
    final String right;
    if (role == '출발') {
      times = [if (departedAt != null) formatTime(departedAt)];
      right = '출발';
    } else if (role == '도착') {
      times = [formatTime(stop.arrivedAt)];
      right = '도착';
    } else {
      times = [
        formatTime(stop.arrivedAt),
        if (departedAt != null) formatTime(departedAt),
      ];
      right = departedAt == null
          ? '머무는 중'
          : '체류 ${minutesBetween(stop.arrivedAt, departedAt)}분';
    }
    final isBase = place?.isBase ?? false;
    final records = view.recordsAt(stop);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 48,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final time in times)
                  Text(
                    time,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 28,
            child: Icon(
              isBase ? Icons.square : Icons.circle_outlined,
              size: 14,
              color: AppColors.textPrimary,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            isBase
                                ? place?.name ?? ''
                                : place?.label ?? '장소 미정',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (stop.baseMismatch)
                            const WarningTag(label: '기지 다름'),
                        ],
                      ),
                    ),
                    Text(
                      right,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                for (final record in records)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        KindTag(kind: record.event.kind),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _CargoLine(
                            cargo: record.cargo,
                            event: record.event,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 정차 사이 구간: n분 주행 / n분 공차 주행
class _LegRow extends StatelessWidget {
  const _LegRow({required this.leg});

  final RunLeg leg;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(width: 48),
        SizedBox(
          width: 28,
          height: 28,
          child: Center(
            child: Container(
              width: 2,
              color: leg.empty ? AppColors.border : AppColors.textSecondary,
            ),
          ),
        ),
        Text(
          leg.empty ? '${leg.minutes}분 공차 주행' : '${leg.minutes}분 주행',
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
      ],
    );
  }
}
