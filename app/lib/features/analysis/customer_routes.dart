import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/theme/app_colors.dart';
import 'package:drivelog/core/widgets/proportion_bar.dart';
import 'package:drivelog/core/widgets/segmented_control.dart';
import 'package:drivelog/features/analysis/analysis_card.dart';
import 'package:drivelog/features/analysis/analysis_models.dart';
import 'package:flutter/material.dart';

/// 도착한 곳 목록의 기준: 옮긴 횟수, 내린 제품 LOT.
typedef _Metric = ({
  String label,
  int Function(PlaceCount) of,
  String Function(int) text,
});

final List<_Metric> _metrics = [
  (label: '횟수', of: (p) => p.count, text: (n) => '${formatNumber(n)}번'),
  (label: 'LOT', of: (p) => p.lots, text: (n) => '${formatNumber(n)} LOT'),
];

/// 고객사 물건이 도착한 곳(설계서 18). 많은 순, 누르면 출발지별로 펼친다.
class DestinationList extends StatefulWidget {
  const DestinationList({
    super.key,
    required this.customerName,
    required this.destinations,
    required this.color,
  });

  final String customerName;
  final List<Destination> destinations;
  final Color color;

  @override
  State<DestinationList> createState() => _DestinationListState();
}

class _DestinationListState extends State<DestinationList> {
  int _metric = 0;
  final _open = <String>{};

  @override
  Widget build(BuildContext context) {
    final metric = _metrics[_metric];
    final rows = [...widget.destinations]
      ..sort((a, b) => metric.of(b.place).compareTo(metric.of(a.place)));
    final max = rows.isEmpty ? 0 : metric.of(rows.first.place);
    final total = rows.fold(0, (sum, d) => sum + d.place.count);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnalysisSectionTitle(text: '${widget.customerName} 물건이 도착한 곳'),
        Text(
          '옮긴 횟수 ${formatNumber(total)}번 · 도착한 곳 기준',
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        SegmentedControl(
          labels: [for (final m in _metrics) m.label],
          current: _metric,
          onSelect: (index) => setState(() => _metric = index),
        ),
        const SizedBox(height: 4),
        for (final (index, row) in rows.indexed)
          _DestinationRow(
            rank: index + 1,
            destination: row,
            metric: metric,
            max: max,
            color: widget.color,
            open: _open.contains(row.place.placeName),
            onTap: () => setState(() {
              final name = row.place.placeName;
              if (!_open.remove(name)) _open.add(name);
            }),
          ),
      ],
    );
  }
}

/// 순위 | → 도착지 | 막대 | 값 | ▾. 펼치면 아래에 출발지별 줄.
class _DestinationRow extends StatelessWidget {
  const _DestinationRow({
    required this.rank,
    required this.destination,
    required this.metric,
    required this.max,
    required this.color,
    required this.open,
    required this.onTap,
  });

  final int rank;
  final Destination destination;
  final _Metric metric;
  final int max;
  final Color color;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final place = destination.place;
    final value = metric.of(place);
    const muted = TextStyle(fontSize: 11, color: AppColors.textMuted);
    const bold = TextStyle(fontSize: 14, fontWeight: FontWeight.w700);

    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    child: Text('$rank', style: muted.copyWith(fontSize: 12)),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 86,
                    child: Text(
                      '→ ${place.placeName}',
                      overflow: TextOverflow.ellipsis,
                      style: bold,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: ProportionBar(
                      fraction: max == 0 ? 0 : value / max,
                      color: color,
                      height: 14,
                      radius: 3,
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 60,
                    child: Text(
                      metric.text(value),
                      textAlign: TextAlign.right,
                      style: bold,
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 14,
                    child: Text(open ? '▴' : '▾', style: muted),
                  ),
                ],
              ),
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.only(left: 24, bottom: 10),
              child: Column(
                children: [
                  for (final origin in destination.origins)
                    _OriginRow(
                      text: '${origin.placeName} → ${place.placeName}',
                      value: metric.text(metric.of(origin)),
                      fraction: value == 0 ? 0 : metric.of(origin) / value,
                      color: color.withValues(alpha: 0.5),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 출발지 → 도착지 | 얇은 막대 | 값.
class _OriginRow extends StatelessWidget {
  const _OriginRow({
    required this.text,
    required this.value,
    required this.fraction,
    required this.color,
  });

  final String text;
  final String value;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 28),
      child: Row(
        children: [
          SizedBox(
            width: 128,
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: AppColors.textBody),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: ProportionBar(
              fraction: fraction,
              color: color,
              height: 8,
              radius: 2,
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: 56,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

/// 품목·공정별 표(설계서 18): 품목(공정) | 인수·인계 | 수량.
class ItemTable extends StatelessWidget {
  const ItemTable({super.key, required this.items});

  final List<ItemRow> items;

  @override
  Widget build(BuildContext context) {
    const header = TextStyle(fontSize: 11, color: AppColors.textMuted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AnalysisSectionTitle(text: '품목·공정별'),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.only(bottom: 4),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.divider)),
          ),
          child: const _TableRow(
            name: Text('품목(공정)', style: header),
            count: Text('인수·인계', textAlign: TextAlign.right, style: header),
            qty: Text('수량', textAlign: TextAlign.right, style: header),
          ),
        ),
        for (final item in items)
          Container(
            constraints: const BoxConstraints(minHeight: 40),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.divider)),
            ),
            child: _TableRow(
              name: Text(
                item.name,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              count: Text(
                '${formatNumber(item.cargoEventCount)}건',
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              qty: Text(
                item.qty == 0
                    ? '-'
                    : '${formatNumber(item.qty)}${item.unit == 'LOT' ? ' LOT' : item.unit}',
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 표 한 줄 칸 나눔: 이름(나머지) | 56 | 96.
class _TableRow extends StatelessWidget {
  const _TableRow({required this.name, required this.count, required this.qty});

  final Widget name;
  final Widget count;
  final Widget qty;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: name),
        SizedBox(width: 56, child: count),
        SizedBox(width: 96, child: qty),
      ],
    );
  }
}
