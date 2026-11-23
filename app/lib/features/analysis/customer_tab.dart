import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/customer_chip.dart';
import 'package:drivelog/core/widgets/segmented_control.dart';
import 'package:drivelog/features/analysis/analysis_filter.dart';
import 'package:drivelog/features/analysis/analysis_models.dart';
import 'package:drivelog/features/analysis/analysis_repository.dart';
import 'package:drivelog/features/analysis/summary_cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 분석 · 고객사 탭(설계서 14): 숫자 카드, 고객사 비교 막대, 고객사 카드.
class CustomerTab extends ConsumerWidget {
  const CustomerTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(analysisFilterProvider);
    return switch (ref.watch(customerAnalysisProvider(filter))) {
      AsyncData(:final value) => RefreshIndicator(
        onRefresh: () => ref.refresh(customerAnalysisProvider(filter).future),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          children: [
            SummaryCards(items: _summaryItems(value.summary)),
            const SizedBox(height: 14),
            if (value.customers.isEmpty)
              const _Empty()
            else ...[
              CustomerComparison(rows: value.customers),
              for (final row in value.customers) ...[
                const SizedBox(height: 14),
                CustomerCard(row: row),
              ],
            ],
          ],
        ),
      ),
      AsyncError() => Center(
        child: TextButton(
          onPressed: () => ref.invalidate(customerAnalysisProvider(filter)),
          child: const Text('분석을 불러오지 못했습니다. 다시 시도'),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

/// 회차 / 하루 평균, 인수·인계 / 회차당, 제품 운반 / LOT.
List<SummaryItem> _summaryItems(AnalysisSummary s) {
  final perDay = s.workDays == 0 ? 0 : (s.runCount / s.workDays).round();
  final perRun = s.runCount == 0
      ? '0'
      : (s.cargoEventCount / s.runCount).toStringAsFixed(1);
  return [
    (
      label: '회차',
      value: formatNumber(s.runCount),
      sub: '하루 평균 ${formatNumber(perDay)}',
    ),
    (
      label: '인수·인계',
      value: '${formatNumber(s.cargoEventCount)}건',
      sub: '회차당 $perRun건',
    ),
    (label: '제품 운반', value: formatNumber(s.productLots), sub: 'LOT'),
  ];
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 40),
      child: Center(
        child: Text('기록이 없습니다.', style: TextStyle(color: AppColors.textMuted)),
      ),
    );
  }
}

/// 비교 기준 하나: 이름, 값 꺼내기, 값 글자.
typedef _Metric = ({
  String label,
  int Function(CustomerRow) of,
  String Function(int) text,
});

final List<_Metric> _metrics = [
  (
    label: '인수·인계',
    of: (row) => row.cargoEventCount,
    text: (n) => '${formatNumber(n)}건',
  ),
  (
    label: '제품 LOT',
    of: (row) => row.productLots,
    text: (n) => '${formatNumber(n)} LOT',
  ),
];

/// 고객사 비교: 기준 고르기 + 고객사별 막대. 막대 길이는 가장 큰 값 기준.
class CustomerComparison extends StatefulWidget {
  const CustomerComparison({super.key, required this.rows});

  final List<CustomerRow> rows;

  @override
  State<CustomerComparison> createState() => _CustomerComparisonState();
}

class _CustomerComparisonState extends State<CustomerComparison> {
  int _metric = 0;

  @override
  Widget build(BuildContext context) {
    final metric = _metrics[_metric];
    final rows = [...widget.rows]
      ..sort((a, b) => metric.of(b).compareTo(metric.of(a)));
    final max = rows.isEmpty ? 0 : metric.of(rows.first);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '고객사 비교',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        SegmentedControl(
          labels: [for (final m in _metrics) m.label],
          current: _metric,
          onSelect: (index) => setState(() => _metric = index),
        ),
        for (final row in rows) ...[
          const SizedBox(height: 10),
          _BarRow(
            name: row.customer.name,
            color: customerColors(row.customer.color).bar,
            fraction: max == 0 ? 0 : metric.of(row) / max,
            value: metric.text(metric.of(row)),
          ),
        ],
      ],
    );
  }
}

/// 이름(70) | 막대 | 값(84).
class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.name,
    required this.color,
    required this.fraction,
    required this.value,
  });

  final String name;
  final Color color;
  final double fraction;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: Row(
        children: [
          SizedBox(
            width: 70,
            child: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 16,
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: AppColors.fill,
                borderRadius: BorderRadius.circular(4),
              ),
              child: FractionallySizedBox(
                widthFactor: fraction,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 84,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// 고객사 카드: 칩·이름, 인수·인계·제품 LOT, 많이 실은 품목·공정, 맡긴 물건·거래처 방문.
class CustomerCard extends StatelessWidget {
  const CustomerCard({super.key, required this.row});

  final CustomerRow row;

  @override
  Widget build(BuildContext context) {
    final customer = row.customer;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CustomerChip(label: customer.shortName, color: customer.color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  customer.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _CardStat(
                label: '인수·인계',
                value: '${formatNumber(row.cargoEventCount)}건',
              ),
              const SizedBox(width: 4),
              _CardStat(label: '제품 LOT', value: formatNumber(row.productLots)),
              const SizedBox(width: 4),
              const Spacer(),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final item in row.topItems)
                _InfoChip(text: '${item.name} ${formatNumber(item.count)}'),
              _InfoChip(
                text:
                    '맡긴 물건 ${formatNumber(row.cargoCount)} · '
                    '거래처 방문 ${formatNumber(row.visitCount)}회',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardStat extends StatelessWidget {
  const _CardStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// 회색 작은 칩: "HE 87", "맡긴 물건 118 · 거래처 방문 13회".
class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        child: Text(
          text,
          style: const TextStyle(fontSize: 12, color: AppColors.textBody),
        ),
      ),
    );
  }
}
