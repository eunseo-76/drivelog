/// 근무. 근무 시작부터 종료까지.
class Shift {
  const Shift({
    required this.id,
    required this.vehicleId,
    required this.shiftType,
    required this.workDate,
    required this.startedAt,
    required this.startKm,
    required this.version,
    this.endedAt,
    this.endKm,
  });

  final String id;
  final String vehicleId;
  final String shiftType;
  final DateTime workDate;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int startKm;
  final int? endKm;
  final int version;

  factory Shift.fromJson(Map<String, dynamic> json) {
    final endedAt = json['ended_at'] as String?;
    return Shift(
      id: json['id'] as String,
      vehicleId: json['vehicle'] as String,
      shiftType: json['shift_type'] as String,
      workDate: DateTime.parse(json['work_date'] as String),
      startedAt: DateTime.parse(json['started_at'] as String),
      endedAt: endedAt == null ? null : DateTime.parse(endedAt),
      startKm: json['start_km'] as int,
      endKm: json['end_km'] as int?,
      version: json['version'] as int,
    );
  }
}

/// 이 시각에 시작하면 주간인지. 서버 shift_type_for와 같은 규칙.
bool isDayShift(
  DateTime at, {
  required String dayStart,
  required String nightStart,
}) {
  int minutesOf(String hhmm) {
    final parts = hhmm.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  final now = at.hour * 60 + at.minute;
  return minutesOf(dayStart) <= now && now < minutesOf(nightStart);
}

/// 정차. 한 장소에 도착해서 출발할 때까지.
class Stop {
  const Stop({
    required this.id,
    required this.shiftId,
    required this.arrivedAt,
    required this.version,
    this.runId,
    this.placeId,
    this.departedAt,
  });

  final String id;
  final String shiftId;
  final String? runId;
  final String? placeId;
  final DateTime arrivedAt;
  final DateTime? departedAt;
  final int version;

  factory Stop.fromJson(Map<String, dynamic> json) {
    final departedAt = json['departed_at'] as String?;
    return Stop(
      id: json['id'] as String,
      shiftId: json['shift'] as String,
      runId: json['run'] as String?,
      placeId: json['place'] as String?,
      arrivedAt: DateTime.parse(json['arrived_at'] as String),
      departedAt: departedAt == null ? null : DateTime.parse(departedAt),
      version: json['version'] as int,
    );
  }
}
