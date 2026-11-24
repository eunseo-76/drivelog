import 'package:drivelog/core/theme/app_colors.dart';
import 'package:flutter/material.dart';

const _weekdays = ['일', '월', '화', '수', '목', '금', '토'];

/// 한 달 달력에 기간을 칠해 보여 준다(설계서 19). 날짜는 시각 없이 비교한다.
/// 오늘은 테두리, [today] 뒤의 날은 흐리게 누를 수 없다. [end]가 null이면 시작일만 고른 상태.
class RangeCalendar extends StatefulWidget {
  const RangeCalendar({
    super.key,
    required this.start,
    required this.end,
    required this.today,
    required this.onDayTap,
  });

  final DateTime? start;
  final DateTime? end;
  final DateTime today;
  final ValueChanged<DateTime> onDayTap;

  @override
  State<RangeCalendar> createState() => _RangeCalendarState();
}

class _RangeCalendarState extends State<RangeCalendar> {
  late DateTime _month = _monthOf(_focus(widget));

  static DateTime _focus(RangeCalendar w) => w.end ?? w.start ?? w.today;

  static DateTime _monthOf(DateTime d) => DateTime(d.year, d.month);

  @override
  void didUpdateWidget(RangeCalendar old) {
    super.didUpdateWidget(old);
    final focus = _focus(widget);
    if (focus != _focus(old)) _month = _monthOf(focus);
  }

  void _move(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) {
    final canNext = _month.isBefore(_monthOf(widget.today));
    final blanks = _month.weekday % 7;
    final days = DateTime(_month.year, _month.month + 1, 0).day;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _MonthArrow(text: '‹', onTap: () => _move(-1)),
            Text(
              '${_month.year}년 ${_month.month}월',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            _MonthArrow(text: '›', onTap: canNext ? () => _move(1) : null),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final name in _weekdays)
              Expanded(
                child: Text(
                  name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 4,
          mainAxisExtent: 40,
          children: [
            for (var i = 0; i < blanks; i++) const SizedBox.shrink(),
            for (var d = 1; d <= days; d++)
              _DayCell(
                day: DateTime(_month.year, _month.month, d),
                start: widget.start,
                end: widget.end,
                today: widget.today,
                onTap: widget.onDayTap,
              ),
          ],
        ),
      ],
    );
  }
}

/// 날짜 한 칸. 시작·끝은 검은 원, 사이는 회색 띠, 오늘은 테두리, 지난 날 뒤는 흐리게.
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.start,
    required this.end,
    required this.today,
    required this.onTap,
  });

  final DateTime day;
  final DateTime? start;
  final DateTime? end;
  final DateTime today;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = !day.isAfter(today);
    final isStart = day == start;
    final isEnd = day == (end ?? start);
    final selected = isStart || isEnd;
    final inBand =
        start != null &&
        end != null &&
        start != end &&
        !day.isBefore(start!) &&
        !day.isAfter(end!);
    const round = Radius.circular(20);

    return GestureDetector(
      onTap: enabled ? () => onTap(day) : null,
      behavior: HitTestBehavior.opaque,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: inBand ? AppColors.fill : null,
          borderRadius: BorderRadius.horizontal(
            left: isStart ? round : Radius.zero,
            right: isEnd ? round : Radius.zero,
          ),
        ),
        child: Center(
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : null,
              shape: BoxShape.circle,
              border: !selected && day == today
                  ? Border.all(color: AppColors.textMuted)
                  : null,
            ),
            child: Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                color: selected
                    ? AppColors.textOnPrimary
                    : enabled
                    ? AppColors.textPrimary
                    : AppColors.border,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 44×36 달 넘김 화살표. 못 넘기면 흐리게.
class _MonthArrow extends StatelessWidget {
  const _MonthArrow({required this.text, required this.onTap});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 44,
        height: 36,
        child: Center(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 18,
              color: onTap == null ? AppColors.border : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
