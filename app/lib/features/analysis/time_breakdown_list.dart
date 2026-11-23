import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/stacked_bar.dart';
import 'package:flutter/material.dart';

/// 근무 시간 4가지(분).
typedef TimeMinutes = ({int drive, int empty, int stay, int baseWait});

/// 근무 시간 막대 칸. 이름은 기사 탭 막대 안에는 짧게, [longNames]면 상세의 줄 이름.
List<BarPart> timeBarParts(TimeMinutes t, {bool longNames = false}) => [
  (label: '주행', value: t.drive, colors: AppColors.timeDrive, hatched: false),
  (
    label: longNames ? '공차 주행' : '공차',
    value: t.empty,
    colors: AppColors.timeEmpty,
    hatched: true,
  ),
  (
    label: longNames ? '거래처 체류' : '체류',
    value: t.stay,
    colors: AppColors.timeStay,
    hatched: false,
  ),
  (
    label: longNames ? '기지 대기' : '대기',
    value: t.baseWait,
    colors: AppColors.timeBaseWait,
    hatched: false,
  ),
];

/// 상세 화면의 시간 나눔(설계서 21, 22): 글자 없는 막대 + 아래 2열로 "주행 31시간 31%".
class TimeBreakdownList extends StatelessWidget {
  const TimeBreakdownList({super.key, required this.minutes});

  final TimeMinutes minutes;

  @override
  Widget build(BuildContext context) {
    final parts = timeBarParts(minutes, longNames: true);
    final total = parts.fold(0, (sum, p) => sum + p.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (total > 0)
          StackedBar(
            height: 22,
            parts: [
              for (final p in parts)
                (
                  label: '',
                  value: p.value,
                  colors: p.colors,
                  hatched: p.hatched,
                ),
            ],
          ),
        const SizedBox(height: 12),
        for (var i = 0; i < parts.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Entry(part: parts[i], total: total),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _Entry(part: parts[i + 1], total: total),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// 색 네모 + 이름, 그 아래 "31시간 31%".
class _Entry extends StatelessWidget {
  const _Entry({required this.part, required this.total});

  final BarPart part;
  final int total;

  @override
  Widget build(BuildContext context) {
    final percent = total == 0 ? 0 : (part.value * 100 / total).round();
    final light = part.colors == AppColors.timeBaseWait;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: CustomPaint(
              painter: part.hatched ? const HatchPainter() : null,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: part.hatched ? null : part.colors.bg,
                  border: light
                      ? Border.all(color: AppColors.borderSoft)
                      : null,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              part.label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            Text.rich(
              TextSpan(
                text: '${(part.value / 60).round()}시간',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
                children: [
                  TextSpan(
                    text: '  $percent%',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
