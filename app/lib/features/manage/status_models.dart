import 'package:drivelog/features/cargo/cargo_models.dart';
import 'package:drivelog/features/shift/shift_models.dart';

/// 현황(`GET status/`). 지금 구간·지난 구간 합계와 차량별 상태.
class Status {
  const Status({
    required this.asOf,
    required this.period,
    required this.previous,
    required this.vehicles,
  });

  final DateTime asOf;
  final PeriodTotal period;
  final PeriodTotal previous;
  final List<VehicleStatus> vehicles;

  factory Status.fromJson(Map<String, dynamic> json) => Status(
    asOf: DateTime.parse(json['as_of'] as String),
    period: PeriodTotal.fromJson(json['period'] as Map<String, dynamic>),
    previous: PeriodTotal.fromJson(json['previous'] as Map<String, dynamic>),
    vehicles: [
      for (final item in json['vehicles'] as List)
        VehicleStatus.fromJson(item as Map<String, dynamic>),
    ],
  );
}

/// 한 구간(근무 날짜 + 주간/야간)의 합계.
class PeriodTotal {
  const PeriodTotal({
    required this.workDate,
    required this.shiftType,
    required this.runCount,
    required this.cargoEventCount,
    required this.productLots,
  });

  final DateTime workDate;
  final String shiftType;
  final int runCount;
  final int cargoEventCount;
  final int productLots;

  factory PeriodTotal.fromJson(Map<String, dynamic> json) => PeriodTotal(
    workDate: DateTime.parse(json['work_date'] as String),
    shiftType: json['shift_type'] as String,
    runCount: json['run_count'] as int,
    cargoEventCount: json['cargo_event_count'] as int,
    productLots: json['product_lots'] as int,
  );
}

/// 현황의 근무와 기사 이름.
typedef StatusShift = ({Shift shift, String driverName});

/// 마지막 정차: 어디에, 언제 도착·출발.
typedef LastStop = ({String placeId, DateTime arrivedAt, DateTime? departedAt});

/// 차 한 대의 지금 상태. 근무 중이 아니면 shift는 null이고 lastShift가 있을 수 있다.
class VehicleStatus {
  const VehicleStatus({
    required this.vehicleId,
    required this.shift,
    required this.runCount,
    required this.lastStop,
    required this.lastRecordedAt,
    required this.loaded,
    required this.lastShift,
  });

  final String vehicleId;
  final StatusShift? shift;
  final int runCount;
  final LastStop? lastStop;
  final DateTime? lastRecordedAt;
  final List<Cargo> loaded;
  final StatusShift? lastShift;

  factory VehicleStatus.fromJson(Map<String, dynamic> json) {
    final stop = json['last_stop'] as Map<String, dynamic>?;
    final recordedAt = json['last_recorded_at'] as String?;
    return VehicleStatus(
      vehicleId: json['vehicle'] as String,
      shift: _statusShift(json['shift']),
      runCount: json['run_count'] as int,
      lastStop: stop == null
          ? null
          : (
              placeId: stop['place'] as String,
              arrivedAt: DateTime.parse(stop['arrived_at'] as String),
              departedAt: switch (stop['departed_at']) {
                final String at => DateTime.parse(at),
                _ => null,
              },
            ),
      lastRecordedAt: recordedAt == null ? null : DateTime.parse(recordedAt),
      loaded: [
        for (final item in json['loaded'] as List)
          Cargo.fromJson(item as Map<String, dynamic>),
      ],
      lastShift: _statusShift(json['last_shift']),
    );
  }
}

StatusShift? _statusShift(Object? json) => switch (json) {
  final Map<String, dynamic> map => (
    shift: Shift.fromJson(map),
    driverName: map['driver_name'] as String,
  ),
  _ => null,
};
