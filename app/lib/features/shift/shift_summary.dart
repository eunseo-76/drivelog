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

  /// 이 근무의 정차에 붙은 기록만 센다. 물건에는 다른 근무의 기록도 붙어 있을 수 있다.
  factory ShiftSummary.from(ShiftProgress progress, List<Cargo> cargos) {
    final stopIds = {for (final stop in progress.stops) stop.id};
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
      runs: progress.runs.length,
      pickups: pickups,
      dropoffs: dropoffs,
      productLots: lots,
    );
  }
}
