import 'package:drivelog/core/format.dart';
import 'package:drivelog/core/widgets/stat_row.dart';
import 'package:drivelog/features/cargo/cargo_models.dart';
import 'package:drivelog/features/shift/shift_models.dart';

/// 근무 요약: 회차 수, 인수·인계 건수, 인수한 제품 LOT 합.
class ShiftSummary {
  const ShiftSummary({
    required this.runs,
    required this.pickups,
    required this.dropoffs,
    required this.productLots,
  });

  final int runs;
  final int pickups;

  /// 일부 인계도 1번에 1건
  final int dropoffs;
  final int productLots;

  /// 인수·인계 n건 (용어집)
  int get cargoEvents => pickups + dropoffs;

  /// 화면의 숫자 칸: 회차, 인수, 인계, 제품 LOT
  List<StatItem> get stats => [
    (value: formatNumber(runs), label: '회차'),
    (value: '${formatNumber(pickups)}건', label: '인수'),
    (value: '${formatNumber(dropoffs)}건', label: '인계'),
    (value: formatNumber(productLots), label: '제품 LOT'),
  ];

  /// 이 근무의 정차에 붙은 기록만 센다. 물건에는 다른 근무의 기록도 붙어 있을 수 있다.
  factory ShiftSummary.count({
    required List<Run> runs,
    required List<Stop> stops,
    required List<Cargo> cargos,
  }) {
    final stopIds = {for (final stop in stops) stop.id};
    var pickups = 0;
    var dropoffs = 0;
    var lots = 0;
    for (final cargo in cargos) {
      for (final event in cargo.events) {
        if (!stopIds.contains(event.stopId)) continue;
        if (event.isPickup) {
          pickups++;
          lots += cargo.lotCount ?? 0;
        } else {
          dropoffs++;
        }
      }
    }
    return ShiftSummary(
      runs: runs.length,
      pickups: pickups,
      dropoffs: dropoffs,
      productLots: lots,
    );
  }
}
