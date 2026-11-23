import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/filter_dropdown.dart';
import 'package:drivelog/features/analysis/analysis_filter.dart';
import 'package:drivelog/features/analysis/period_sheet.dart';
import 'package:drivelog/features/masters/master_models.dart';
import 'package:drivelog/features/masters/masters_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// ‹ [이번 달 10/1–10/13 ▾] ›. 가운데를 누르면 기간 시트, 화살표는 한 단위씩.
class PeriodBar extends ConsumerWidget {
  const PeriodBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(analysisFilterProvider).period;
    final notifier = ref.read(analysisFilterProvider.notifier);
    final today = dateOnly(DateTime.now());
    VoidCallback? go(int step) => switch (movePeriod(period, step, today)) {
      final next? => () => notifier.setPeriod(next),
      null => null,
    };

    return Row(
      children: [
        _PeriodArrow(text: '‹', onTap: go(-1)),
        const SizedBox(width: 4),
        Expanded(
          child: _PeriodBox(
            name: periodName(period, today),
            range: periodRange(period),
            onTap: () async {
              final picked = await showPeriodSheet(context, period);
              if (picked != null) notifier.setPeriod(picked);
            },
          ),
        ),
        const SizedBox(width: 4),
        _PeriodArrow(text: '›', onTap: go(1)),
      ],
    );
  }
}

class _PeriodBox extends StatelessWidget {
  const _PeriodBox({
    required this.name,
    required this.range,
    required this.onTap,
  });

  final String? name;
  final String range;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.borderSoft),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (name case final name?) ...[
              Text(
                name,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              range,
              style: const TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 6),
            const Text(
              '▾',
              style: TextStyle(fontSize: 14, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// 36×40 기간 화살표. 못 움직이면 흐리게.
class _PeriodArrow extends StatelessWidget {
  const _PeriodArrow({required this.text, required this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 36,
        height: 40,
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

/// 차량 고르기 알약 버튼 "전체 ▼".
class VehiclePill extends ConsumerWidget {
  const VehiclePill({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehicles = ref.watch(allVehiclesProvider).value ?? const <Vehicle>[];
    final vehicleId = ref.watch(analysisFilterProvider).vehicleId;

    return Align(
      alignment: Alignment.centerLeft,
      child: FilterDropdown(
        menuWidth: 200,
        selected: vehicleId,
        options: [
          (id: null, label: '전체'),
          for (final v in vehicles)
            (id: v.id, label: '${v.modelName} ${v.name}'),
        ],
        onSelected: ref.read(analysisFilterProvider.notifier).setVehicle,
        button: (label, onTap) => _Pill(label: label, onTap: onTap),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 34,
        padding: const EdgeInsets.only(left: 12, right: 10),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.borderSoft),
          borderRadius: BorderRadius.circular(17),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 4),
            const Text('▼', style: TextStyle(fontSize: 10)),
          ],
        ),
      ),
    );
  }
}

/// 밑줄 탭: 고른 탭은 굵은 글자 + 아래 굵은 선.
class UnderlineTabs extends StatelessWidget {
  const UnderlineTabs({
    super.key,
    required this.labels,
    required this.current,
    required this.onSelect,
  });

  final List<String> labels;
  final int current;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.fill)),
      ),
      child: Row(
        children: [
          for (final (index, label) in labels.indexed)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelect(index),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: index == current
                        ? const Border(
                            bottom: BorderSide(
                              color: AppColors.primary,
                              width: 2,
                            ),
                          )
                        : null,
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: index == current
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: index == current
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
