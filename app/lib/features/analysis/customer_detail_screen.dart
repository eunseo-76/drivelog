import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/widgets/customer_chip.dart';
import 'package:drivelog/core/widgets/daily_bar_chart.dart';
import 'package:drivelog/features/analysis/analysis_card.dart';
import 'package:drivelog/features/analysis/analysis_detail_header.dart';
import 'package:drivelog/features/analysis/analysis_filter.dart';
import 'package:drivelog/features/analysis/analysis_header.dart';
import 'package:drivelog/features/analysis/analysis_models.dart';
import 'package:drivelog/features/analysis/analysis_repository.dart';
import 'package:drivelog/features/analysis/analysis_tab_body.dart';
import 'package:drivelog/features/analysis/customer_routes.dart';
import 'package:drivelog/features/analysis/summary_cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 날짜별 그래프를 그리는 가장 긴 기간(일). 더 길면 막대가 너무 가늘어서 숨긴다.
const _maxChartDays = 31;

/// 고객사 상세(설계서 18). 하위 탭: 요약, 보낸 곳·품목. 기간·차량은 분석 화면에서 고른 그대로.
class CustomerDetailScreen extends ConsumerStatefulWidget {
  const CustomerDetailScreen({super.key, required this.customerId});

  final String customerId;

  @override
  ConsumerState<CustomerDetailScreen> createState() =>
      _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends ConsumerState<CustomerDetailScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(analysisFilterProvider);
    final provider = customerDetailProvider((
      customerId: widget.customerId,
      filter: filter,
    ));
    final customer = ref.watch(provider).value?.customer;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnalysisDetailHeader(
              title: customer?.name ?? '',
              leading: customer == null
                  ? null
                  : CustomerChip(
                      label: customer.shortName,
                      color: customer.color,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: UnderlineTabs(
                labels: const ['요약', '보낸 곳·품목'],
                current: _tab,
                onSelect: (index) => setState(() => _tab = index),
              ),
            ),
            Expanded(
              child: AnalysisTabBody(
                provider: provider,
                builder: (detail) => _tab == 0
                    ? _summary(detail, filter.period)
                    : _routes(detail),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 요약: 숫자 카드 + 일별 인수·인계 그래프.
  List<Widget> _summary(CustomerDetail detail, AnalysisPeriod period) {
    final others = [
      for (final q in detail.otherQty)
        '${q.item} ${formatNumber(q.qty)}${q.unit}',
    ].join(' · ');
    return [
      SummaryCards(
        columns: 2,
        items: [
          (
            label: '인수·인계',
            value: '${formatNumber(detail.cargoEventCount)}건',
            sub: '',
          ),
          (
            label: '수량',
            value: '${formatNumber(detail.productLots)} LOT',
            sub: others,
          ),
          (
            label: '싣고 달린 시간',
            value: formatDuration(detail.loadedMinutes),
            sub: '',
          ),
        ],
      ),
      if (periodDays(period) <= _maxChartDays) ...[
        const SizedBox(height: 18),
        const AnalysisSectionTitle(text: '일별 인수·인계 건수'),
        const SizedBox(height: 10),
        DailyBarChart(
          start: period.start,
          end: period.end,
          values: {for (final d in detail.daily) d.date: d.value},
          color: customerColors(detail.customer.color).bar,
          maxDays: _maxChartDays,
        ),
      ],
    ];
  }

  /// 보낸 곳·품목: 도착한 곳 목록 + 품목·공정별 표.
  List<Widget> _routes(CustomerDetail detail) {
    if (detail.destinations.isEmpty && detail.items.isEmpty) {
      return const [AnalysisEmpty()];
    }
    return [
      DestinationList(
        customerName: detail.customer.name,
        destinations: detail.destinations,
        color: customerColors(detail.customer.color).bar,
      ),
      const SizedBox(height: 18),
      ItemTable(items: detail.items),
    ];
  }
}
