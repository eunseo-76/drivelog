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
