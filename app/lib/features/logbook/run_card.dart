import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/customer_chip.dart';
import 'package:drivelog/core/widgets/warning_tag.dart';
import 'package:drivelog/features/cargo/cargo_models.dart';
import 'package:drivelog/features/cargo/loaded_cargo_tile.dart';
import 'package:drivelog/features/logbook/run_timeline.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 회차 카드: 번호, 시각, 인수·인계 건수, 경로, 물건 칩.
class RunCard extends ConsumerWidget {
  const RunCard({super.key, required this.view, this.onTap});

  final RunView view;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final places = ref.watch(allPlacesProvider).value ?? const <Place>[];
    final run = view.run;
    final endedAt = run.endedAt;
    final time = endedAt == null
        ? '${formatTime(run.startedAt)}– · 진행 중'
        : '${formatTime(run.startedAt)}–${formatTime(endedAt)} · '
              '${minutesBetween(run.startedAt, endedAt)}분';
    final String status;
    if (view.isOpen) {
      status = '진행 중';
    } else if (view.isEmpty) {
      status = '공차 회차 · 인수·인계 없음';
    } else {
      status = '인수·인계 ${view.records.length}건';
    }
    final route = [
      for (final stop in view.stops)
        places.where((p) => p.id == stop.placeId).firstOrNull?.label ?? '장소 미정',
    ].join(' › ');
    final baseMismatch = view.stops.any((stop) => stop.baseMismatch);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 28,
              child: Text(
                '${view.number}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          time,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Text(
                        status,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (baseMismatch) ...[
                        const SizedBox(width: 4),
                        const WarningTag(label: '기지 다름'),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    route,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (view.cargos.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final cargo in view.cargos)
                          _CargoChip(cargo: cargo),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(left: 4, top: 18),
              child: Icon(Icons.chevron_right, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// 고객사 색 칩에 물건 제목까지. 예: [KP 베이킹 10 LOT]
class _CargoChip extends ConsumerWidget {
  const _CargoChip({required this.cargo});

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
    final title = cargoTitle(
      cargo,
      itemTypes.where((i) => i.id == cargo.itemTypeId).firstOrNull,
      processes.where((p) => p.id == cargo.processId).firstOrNull,
      showRemaining: false,
    );
    return CustomerChip(
      label: '${customer?.shortName ?? ''} $title',
      color: customer?.color ?? '',
    );
  }
}

/// 회차 사이 간격 줄: 가운데 글자, 양옆 점선. 예: 다음 회차까지 80분
class RunGap extends StatelessWidget {
  const RunGap({super.key, required this.minutes});

  final int minutes;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          const Expanded(child: _DashedLine()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '다음 회차까지 $minutes분',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const Expanded(child: _DashedLine()),
        ],
      ),
    );
  }
}

/// 1px 가로 점선(설계서의 border dashed).
class _DashedLine extends StatelessWidget {
  const _DashedLine();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: const Size.fromHeight(1), painter: _DashPainter());
  }
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, 0), Offset(x + 3, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter oldDelegate) => false;
}
