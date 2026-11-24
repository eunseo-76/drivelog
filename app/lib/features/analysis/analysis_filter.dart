import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 기간 단위. ‹ ›를 누르면 이 단위만큼 움직인다. custom은 같은 날 수만큼.
enum PeriodUnit { day, week, month, custom }

/// 분석 기간. 근무 날짜(야간은 시작한 날) 기준, 시각 없는 날짜.
typedef AnalysisPeriod = ({DateTime start, DateTime end, PeriodUnit unit});

/// 분석 조건: 기간 + 차량(null이면 전체). 4개 탭이 같이 쓴다.
typedef AnalysisFilter = ({AnalysisPeriod period, String? vehicleId});

DateTime dateOnly(DateTime at) => DateTime(at.year, at.month, at.day);

DateTime _addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

DateTime _earlier(DateTime a, DateTime b) => a.isBefore(b) ? a : b;

/// 기간 시트의 빠른 선택. 주는 월요일부터.
enum PeriodPreset {
  yesterday('어제'),
  thisWeek('이번 주'),
  lastWeek('지난 주'),
  thisMonth('이번 달'),
  lastMonth('지난 달');

  const PeriodPreset(this.label);

  final String label;

  AnalysisPeriod of(DateTime today) {
    final monday = _addDays(today, 1 - today.weekday);
    return switch (this) {
      yesterday => (
        start: _addDays(today, -1),
        end: _addDays(today, -1),
        unit: PeriodUnit.day,
      ),
      thisWeek => (start: monday, end: today, unit: PeriodUnit.week),
      lastWeek => (
        start: _addDays(monday, -7),
        end: _addDays(monday, -1),
        unit: PeriodUnit.week,
      ),
      thisMonth => (
        start: DateTime(today.year, today.month),
        end: today,
        unit: PeriodUnit.month,
      ),
      lastMonth => (
        start: DateTime(today.year, today.month - 1),
        end: DateTime(today.year, today.month, 0),
        unit: PeriodUnit.month,
      ),
    };
  }

  /// 이 기간이 빠른 선택 중 하나와 같으면 그것.
  static PeriodPreset? match(AnalysisPeriod period, DateTime today) {
    for (final preset in values) {
      final p = preset.of(today);
      if (p.start == period.start && p.end == period.end) return preset;
    }
    return null;
  }
}

/// 기간의 날 수. 10/1–10/13 → 13.
int periodDays(AnalysisPeriod period) =>
    period.end.difference(period.start).inDays + 1;

/// 한 단위 앞(‹, -1)이나 뒤(›, +1). 오늘을 넘으면 오늘까지로 자르고, 시작이 오늘 뒤면 null.
AnalysisPeriod? movePeriod(AnalysisPeriod period, int step, DateTime today) {
  final s = period.start;
  final (DateTime start, DateTime end) = switch (period.unit) {
    PeriodUnit.day => (_addDays(s, step), _addDays(s, step)),
    PeriodUnit.week => (_addDays(s, 7 * step), _addDays(s, 7 * step + 6)),
    PeriodUnit.month => (
      DateTime(s.year, s.month + step),
      DateTime(s.year, s.month + step + 1, 0),
    ),
    PeriodUnit.custom => (
      _addDays(s, periodDays(period) * step),
      _addDays(s, periodDays(period) * (step + 1) - 1),
    ),
  };
  if (start.isAfter(today)) return null;
  return (start: start, end: _earlier(end, today), unit: period.unit);
}

/// 굵은 이름: 이번 달, 지난 주, 9월 같은 것. 이름이 없는 기간이면 null.
String? periodName(AnalysisPeriod period, DateTime today) {
  if (PeriodPreset.match(period, today) case final preset?) {
    return preset.label;
  }
  if (period.unit != PeriodUnit.month) return null;
  final start = period.start;
  return start.year == today.year
      ? '${start.month}월'
      : '${start.year}년 ${start.month}월';
}

/// 위쪽 설명 글자: "이번 달 10/1–10/13". 이름이 없으면 범위만.
String periodLabel(AnalysisPeriod period, DateTime today) =>
    [?periodName(period, today), periodRange(period)].join(' ');

/// 10/1–10/13, 하루면 10/13.
String periodRange(AnalysisPeriod period) {
  String md(DateTime d) => '${d.month}/${d.day}';
  return period.start == period.end
      ? md(period.start)
      : '${md(period.start)}–${md(period.end)}';
}

class AnalysisFilterNotifier extends Notifier<AnalysisFilter> {
  @override
  AnalysisFilter build() => (
    period: PeriodPreset.thisMonth.of(dateOnly(DateTime.now())),
    vehicleId: null,
  );

  void setPeriod(AnalysisPeriod period) =>
      state = (period: period, vehicleId: state.vehicleId);

  void setVehicle(String? vehicleId) =>
      state = (period: state.period, vehicleId: vehicleId);
}

/// 지금 고른 분석 조건. 탭을 옮겨도 그대로.
final analysisFilterProvider =
    NotifierProvider<AnalysisFilterNotifier, AnalysisFilter>(
      AnalysisFilterNotifier.new,
    );
