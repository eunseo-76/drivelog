/// 분석 위쪽 숫자 칸: 회차, 근무한 날, 인수·인계, 제품 LOT.
class AnalysisSummary {
  const AnalysisSummary({
    required this.runCount,
    required this.workDays,
    required this.cargoEventCount,
    required this.productLots,
  });

  final int runCount;
  final int workDays;
  final int cargoEventCount;
  final int productLots;

  factory AnalysisSummary.fromJson(Map<String, dynamic> json) =>
      AnalysisSummary(
        runCount: json['run_count'] as int,
        workDays: json['work_days'] as int,
        cargoEventCount: json['cargo_event_count'] as int,
        productLots: json['product_lots'] as int,
      );
}

/// 분석에 나온 고객사. 사용 중지된 고객사도 이름이 온다.
typedef AnalysisCustomer = ({
  String id,
  String name,
  String shortName,
  String color,
});

/// 많이 실은 품목·공정 하나. 예: HE 87.
typedef TopItem = ({String name, int count});

/// 고객사 한 곳의 숫자. 다른 고객사와 더하거나 비율로 쓰지 않는다.
class CustomerRow {
  const CustomerRow({
    required this.customer,
    required this.cargoEventCount,
    required this.productLots,
    required this.topItems,
    required this.cargoCount,
    required this.visitCount,
  });

  final AnalysisCustomer customer;
  final int cargoEventCount;
  final int productLots;
  final List<TopItem> topItems;
  final int cargoCount;
  final int visitCount;

  factory CustomerRow.fromJson(Map<String, dynamic> json) {
    final customer = json['customer'] as Map<String, dynamic>;
    return CustomerRow(
      customer: (
        id: customer['id'] as String,
        name: customer['name'] as String,
        shortName: customer['short_name'] as String,
        color: customer['color'] as String,
      ),
      cargoEventCount: json['cargo_event_count'] as int,
      productLots: json['product_lots'] as int,
      topItems: [
        for (final item in json['top_items'] as List)
          (
            name: (item as Map<String, dynamic>)['name'] as String,
            count: item['count'] as int,
          ),
      ],
      cargoCount: json['cargo_count'] as int,
      visitCount: json['visit_count'] as int,
    );
  }
}

/// 고객사 탭(`GET analysis/customers/`).
class CustomerAnalysis {
  const CustomerAnalysis({required this.summary, required this.customers});

  final AnalysisSummary summary;
  final List<CustomerRow> customers;

  factory CustomerAnalysis.fromJson(Map<String, dynamic> json) =>
      CustomerAnalysis(
        summary: AnalysisSummary.fromJson(
          json['summary'] as Map<String, dynamic>,
        ),
        customers: [
          for (final item in json['customers'] as List)
            CustomerRow.fromJson(item as Map<String, dynamic>),
        ],
      );
}
