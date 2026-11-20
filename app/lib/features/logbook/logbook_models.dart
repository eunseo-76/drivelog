import 'package:drivelog/features/cargo/cargo_models.dart';
import 'package:drivelog/features/shift/shift_models.dart';

/// 근무 하나의 운행 기록 (`GET shifts/<id>/logbook/`).
class ShiftLogbook {
  const ShiftLogbook({
    required this.shift,
    required this.runs,
    required this.stops,
    required this.cargos,
  });

  final Shift shift;
  final List<Run> runs;
  final List<Stop> stops;
  final List<Cargo> cargos;

  factory ShiftLogbook.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) fromJson) => [
      for (final item in json[key] as List)
        fromJson(item as Map<String, dynamic>),
    ];
    return ShiftLogbook(
      shift: Shift.fromJson(json['shift'] as Map<String, dynamic>),
      runs: list('runs', Run.fromJson),
      stops: list('stops', Stop.fromJson),
      cargos: list('cargos', Cargo.fromJson),
    );
  }
}

/// 월별 목록의 근무 한 줄. 회차 수, 인수·인계 수를 함께.
class ShiftListItem {
  const ShiftListItem({
    required this.shift,
    required this.runCount,
    required this.cargoEventCount,
  });

  final Shift shift;
  final int runCount;
  final int cargoEventCount;

  factory ShiftListItem.fromJson(Map<String, dynamic> json) {
    return ShiftListItem(
      shift: Shift.fromJson(json),
      runCount: json['run_count'] as int,
      cargoEventCount: json['cargo_event_count'] as int,
    );
  }
}
