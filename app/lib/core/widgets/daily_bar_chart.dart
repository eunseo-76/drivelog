import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

/// 날짜별 세로 막대 그래프(설계서 18, 21, 22). 막대 위 값, 아래 날짜, 토·일은 빨간 글자.
/// [values]에 없는 날은 0. 날이 [maxDays]보다 많으면 아무것도 그리지 않는다.
class DailyBarChart extends StatelessWidget {
  const DailyBarChart({
    super.key,
    required this.start,
    required this.end,
    required this.values,
    required this.color,
    this.maxDays = 31,
    this.barHeight = 64,
  });

  final DateTime start;
  final DateTime end;
  final Map<DateTime, int> values;
  final Color color;
  final int maxDays;
  final double barHeight;

  @override
  Widget build(BuildContext context) {
    final days = [
      for (
        var d = start;
        !d.isAfter(end);
        d = DateTime(d.year, d.month, d.day + 1)
      )
        d,
    ];
    if (days.isEmpty || days.length > maxDays) return const SizedBox.shrink();
    final max = days.fold(0, (m, d) => (values[d] ?? 0) > m ? values[d]! : m);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (index, day) in days.indexed) ...[
          if (index > 0) const SizedBox(width: 3),
          Expanded(
            child: _DayBar(
              day: day,
              value: values[day] ?? 0,
              fraction: max == 0 ? 0 : (values[day] ?? 0) / max,
              color: color,
              barHeight: barHeight,
            ),
          ),
        ],
      ],
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.day,
    required this.value,
    required this.fraction,
    required this.color,
    required this.barHeight,
  });

  final DateTime day;
  final int value;
  final double fraction;
  final Color color;
  final double barHeight;

  @override
  Widget build(BuildContext context) {
    final weekend =
        day.weekday == DateTime.saturday || day.weekday == DateTime.sunday;
    const small = TextStyle(fontSize: 10, color: AppColors.textMuted);
    return Column(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value == 0 ? '' : '$value', style: small),
        ),
        const SizedBox(height: 2),
        SizedBox(
          height: barHeight,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: fraction,
              widthFactor: 1,
              child: ColoredBox(color: color),
            ),
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${day.day}',
            style: small.copyWith(
              color: weekend ? AppColors.weekend : AppColors.textMuted,
            ),
          ),
        ),
      ],
    );
  }
}
