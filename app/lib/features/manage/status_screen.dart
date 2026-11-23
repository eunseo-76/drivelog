import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/stat_row.dart';
import 'package:drivelog/features/manage/manage_repository.dart';
import 'package:drivelog/features/manage/status_models.dart';
import 'package:drivelog/features/manage/vehicle_status_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// 현황(설계서 13). 위쪽 합계는 고정, 차량 카드만 스크롤. 아래로 당기면 새로 받는다.
class StatusScreen extends ConsumerWidget {
  const StatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(statusProvider);
    final Widget body = switch (status) {
      AsyncData(:final value) => _StatusBody(status: value),
      AsyncError() => Center(
        child: TextButton(
          onPressed: () => ref.invalidate(statusProvider),
          child: const Text('현황을 불러오지 못했습니다. 다시 시도'),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
    return Scaffold(body: SafeArea(child: body));
  }
}

class _StatusBody extends ConsumerWidget {
  const _StatusBody({required this.status});

  final Status status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        _StatusHeader(status: status),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.refresh(statusProvider.future),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              children: [
                const Text(
                  '차량',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                for (final vehicle in status.vehicles) ...[
                  const SizedBox(height: 8),
                  VehicleStatusCard(status: vehicle, asOf: status.asOf),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 제목·기준 시각, 지금 구간 숫자 칸, 지난 근무 줄. 아래 테두리.
class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.status});

  final Status status;

  @override
  Widget build(BuildContext context) {
    final period = status.period;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.fill)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '현황',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          Text(
            '${DateFormat('yyyy년 M월 d일').format(period.workDate)} '
            '${shiftTypeLabel(period.shiftType)} · '
            '${formatTime(status.asOf)} 기준',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          StatRow(
            size: StatSize.medium,
            items: [
              (value: formatNumber(period.runCount), label: '회차'),
              (
                value: '${formatNumber(period.cargoEventCount)}건',
                label: '인수·인계',
              ),
              (value: formatNumber(period.productLots), label: '제품 LOT'),
            ],
          ),
          const SizedBox(height: 10),
          _PreviousLine(previous: status.previous),
        ],
      ),
    );
  }
}

/// 지난 근무(주간) · n회차 · 인수·인계 n건 · n LOT ›. 누르면 분석.
class _PreviousLine extends StatelessWidget {
  const _PreviousLine({required this.previous});

  final PeriodTotal previous;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.go('/analysis'),
      behavior: HitTestBehavior.opaque,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 36),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '지난 근무(${shiftTypeLabel(previous.shiftType)}) · '
                '${formatNumber(previous.runCount)}회차 · '
                '인수·인계 ${formatNumber(previous.cargoEventCount)}건 · '
                '${formatNumber(previous.productLots)} LOT',
                style: const TextStyle(fontSize: 13, color: AppColors.textBody),
              ),
            ),
            const Text('›', style: TextStyle(color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }
}
