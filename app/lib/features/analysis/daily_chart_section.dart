import 'package:drivelog/core/widgets/daily_bar_chart.dart';
import 'package:drivelog/core/widgets/segmented_control.dart';
import 'package:drivelog/features/analysis/analysis_card.dart';
import 'package:drivelog/features/analysis/analysis_filter.dart';
import 'package:flutter/material.dart';

/// 그래프에 그릴 값 하나: 이름과 날짜별 값.
typedef DailySeries = ({String label, Map<DateTime, int> values});

/// 날짜별 그래프를 그리는 가장 긴 기간(일). 더 길면 막대가 너무 가늘어서 칸째 숨긴다.
const maxChartDays = 31;

/// 제목 + (값이 여럿이면) 오른쪽 작은 전환 버튼 + 날짜별 막대 그래프. 처음엔 첫 값.
class DailyChartSection extends StatefulWidget {
  const DailyChartSection({
    super.key,
    required this.title,
    required this.period,
    required this.series,
    required this.color,
  });

  final String title;
  final AnalysisPeriod period;
  final List<DailySeries> series;
  final Color color;

  @override
  State<DailyChartSection> createState() => _DailyChartSectionState();
}

class _DailyChartSectionState extends State<DailyChartSection> {
  int _current = 0;

  @override
  Widget build(BuildContext context) {
    if (periodDays(widget.period) > maxChartDays) {
      return const SizedBox.shrink();
    }
    final series = widget.series;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            AnalysisSectionTitle(text: widget.title),
            if (series.length > 1)
              SegmentedControl(
                itemWidth: 56,
                labels: [for (final s in series) s.label],
                current: _current,
                onSelect: (index) => setState(() => _current = index),
              ),
          ],
        ),
        const SizedBox(height: 12),
        DailyBarChart(
          start: widget.period.start,
          end: widget.period.end,
          values: series[_current].values,
          color: widget.color,
          maxDays: maxChartDays,
          barHeight: 96,
        ),
      ],
    );
  }
}
