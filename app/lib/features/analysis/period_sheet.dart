import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/primary_button.dart';
import 'package:drivelog/core/widgets/range_calendar.dart';
import 'package:drivelog/features/analysis/analysis_filter.dart';
import 'package:flutter/material.dart';

/// 서버가 받는 가장 긴 기간(일).
const _maxDays = 366;

/// 기간 시트(설계서 19)를 열고, 고른 기간을 돌려준다. 닫으면 null.
Future<AnalysisPeriod?> showPeriodSheet(
  BuildContext context,
  AnalysisPeriod current,
) {
  return showModalBottomSheet<AnalysisPeriod>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (context) => _PeriodSheet(current: current),
  );
}

class _PeriodSheet extends StatefulWidget {
  const _PeriodSheet({required this.current});

  final AnalysisPeriod current;

  @override
  State<_PeriodSheet> createState() => _PeriodSheetState();
}

class _PeriodSheetState extends State<_PeriodSheet> {
  final _today = dateOnly(DateTime.now());
  late DateTime? _start = widget.current.start;
  late DateTime? _end = widget.current.end;
  late bool _custom = widget.current.unit == PeriodUnit.custom;

  AnalysisPeriod? get _draft {
    final start = _start;
    if (start == null) return null;
    final period = (start: start, end: _end ?? start, unit: PeriodUnit.custom);
    if (_custom) return period;
    final unit = switch (PeriodPreset.match(period, _today)) {
      PeriodPreset.yesterday => PeriodUnit.day,
      PeriodPreset.thisWeek || PeriodPreset.lastWeek => PeriodUnit.week,
      PeriodPreset.thisMonth || PeriodPreset.lastMonth => PeriodUnit.month,
      null => PeriodUnit.custom,
    };
    return (start: period.start, end: period.end, unit: unit);
  }

  void _pickPreset(PeriodPreset preset) {
    final period = preset.of(_today);
    setState(() {
      _start = period.start;
      _end = period.end;
      _custom = false;
    });
  }

  void _pickCustom() => setState(() {
    _start = null;
    _end = null;
    _custom = true;
  });

  /// 첫 탭은 시작일, 다음 탭은 끝날. 시작보다 앞을 누르면 시작일을 바꾼다.
  void _pickDay(DateTime day) => setState(() {
    _custom = true;
    final start = _start;
    if (start == null || _end != null || day.isBefore(start)) {
      _start = day;
      _end = null;
    } else {
      _end = day;
    }
  });

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final selected = _custom || draft == null
        ? null
        : PeriodPreset.match(draft, _today);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Handle(),
            const SizedBox(height: 14),
            const _SheetTitle(),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              mainAxisExtent: 44,
              children: [
                for (final preset in PeriodPreset.values)
                  _PresetButton(
                    label: preset.label,
                    selected: preset == selected,
                    onTap: () => _pickPreset(preset),
                  ),
                _PresetButton(
                  label: '직접 선택',
                  selected: _custom,
                  onTap: _pickCustom,
                ),
              ],
            ),
            const SizedBox(height: 14),
            RangeCalendar(
              start: _start,
              end: _end,
              today: _today,
              onDayTap: _pickDay,
            ),
            const SizedBox(height: 14),
            const Text(
              '야간 근무는 시작한 날짜로 집계',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            _ApplyButton(period: draft),
          ],
        ),
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: AppColors.borderSoft,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}

/// "기간" + 닫기 ×.
class _SheetTitle extends StatelessWidget {
  const _SheetTitle();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          '기간',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        GestureDetector(
          onTap: () => Navigator.pop(context),
          behavior: HitTestBehavior.opaque,
          child: const SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Text(
                '×',
                style: TextStyle(fontSize: 20, color: AppColors.textSecondary),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 빠른 선택 버튼. 고른 것은 굵은 테두리 + 굵은 글자.
class _PresetButton extends StatelessWidget {
  const _PresetButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.borderSoft,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

/// "10/1–10/13 (13일) 보기". 날짜를 안 골랐거나 너무 길면 누를 수 없다.
class _ApplyButton extends StatelessWidget {
  const _ApplyButton({required this.period});

  final AnalysisPeriod? period;

  @override
  Widget build(BuildContext context) {
    final p = period;
    final String label;
    VoidCallback? onTap;
    if (p == null) {
      label = '날짜를 골라 주세요';
    } else if (periodDays(p) > _maxDays) {
      label = '$_maxDays일까지 볼 수 있습니다';
    } else {
      label = '${periodRange(p)} (${periodDays(p)}일) 보기';
      onTap = () => Navigator.pop(context, p);
    }
    return PrimaryButton(
      label: label,
      onPressed: onTap,
      height: 52,
      radius: 12,
      fontSize: 16,
    );
  }
}
