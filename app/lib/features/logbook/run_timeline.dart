import 'package:drivelog/core/format.dart';
import 'package:drivelog/features/cargo/cargo_models.dart';
import 'package:drivelog/features/logbook/logbook_models.dart';
import 'package:drivelog/features/shift/shift_models.dart';

/// 인수·인계 기록 하나와 그 물건.
typedef RunRecord = ({Cargo cargo, CargoEvent event});

/// 구간: 한 정차에서 출발해 다음 정차에 도착할 때까지(용어집).
class RunLeg {
  const RunLeg({required this.from, required this.to, required this.empty});

  final Stop from;
  final Stop to;

  /// 공차 구간: 출발할 때 차에 실린 물건이 없음
  final bool empty;

  /// 보이는 시각끼리 뺀 분
  int get minutes => minutesBetween(from.departedAt!, to.arrivedAt);
}

/// 회차 하나를 화면에 그릴 수 있게 모은 것.
class RunView {
  const RunView({
    required this.number,
    required this.run,
    required this.start,
    required this.middle,
    required this.end,
    required this.records,
    required this.legs,
    required this.nextStartedAt,
  });

  /// 1부터
  final int number;
  final Run run;

  /// 출발한 기지 정차
  final Stop? start;

  /// 회차 가운데 정차들
  final List<Stop> middle;

  /// 돌아온 기지 정차. 진행 중이면 null
  final Stop? end;

  /// 이 회차의 인수·인계 (시각 순)
  final List<RunRecord> records;
  final List<RunLeg> legs;

  /// 다음 회차의 시작 시각. 마지막 회차면 null
  final DateTime? nextStartedAt;

  bool get isOpen => run.endedAt == null;

  /// 공차 회차
  bool get isEmpty => records.isEmpty;

  /// 출발 기지 + 가운데 정차 + 돌아온 기지
  List<Stop> get stops => [?start, ...middle, ?end];

  int get driveMinutes => legs.fold(0, (sum, leg) => sum + leg.minutes);

  int get emptyMinutes =>
      legs.where((leg) => leg.empty).fold(0, (sum, leg) => sum + leg.minutes);

  /// 가운데 정차의 체류 합. 기지에서 머문 시간은 회차 밖(기지 대기).
  int get stayMinutes => middle
      .where((stop) => stop.departedAt != null)
      .fold(
        0,
        (sum, stop) => sum + minutesBetween(stop.arrivedAt, stop.departedAt!),
      );

  /// 이 회차에서 인수·인계한 물건 (중복 없이, 처음 기록된 순)
  List<Cargo> get cargos {
    final seen = <String>{};
    return [
      for (final record in records)
        if (seen.add(record.cargo.id)) record.cargo,
    ];
  }

  /// 이 정차에서 한, 이 회차의 인수·인계
  List<RunRecord> recordsAt(Stop stop) =>
      records.where((record) => record.event.stopId == stop.id).toList();
}

/// 근무의 회차를 순서대로 정리한다.
List<RunView> buildRuns(ShiftLogbook logbook) {
  final runs = [...logbook.runs]
    ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  final stops = [...logbook.stops]
    ..sort((a, b) => a.arrivedAt.compareTo(b.arrivedAt));
  final records = <RunRecord>[
    for (final cargo in logbook.cargos)
      for (final event in cargo.events) (cargo: cargo, event: event),
  ]..sort((a, b) => a.event.recordedAt.compareTo(b.event.recordedAt));

  return [
    for (var i = 0; i < runs.length; i++)
      _buildRun(
        number: i + 1,
        run: runs[i],
        next: i + 1 < runs.length ? runs[i + 1] : null,
        stops: stops,
        records: records,
        cargos: logbook.cargos,
      ),
  ];
}

/// 기지 정차는 앞 회차의 끝이자 다음 회차의 시작이다.
/// 기지에서의 인계는 도착한 회차, 인수는 출발하는 회차에 넣는다(용어집 '회차').
RunView _buildRun({
  required int number,
  required Run run,
  required Run? next,
  required List<Stop> stops,
  required List<RunRecord> records,
  required List<Cargo> cargos,
}) {
  final endedAt = run.endedAt;
  final start = stops
      .where(
        (s) =>
            s.runId == null &&
            s.departedAt != null &&
            s.departedAt!.isAtSameMomentAs(run.startedAt),
      )
      .firstOrNull;
  final middle = stops.where((s) => s.runId == run.id).toList();
  final end = endedAt == null
      ? null
      : stops
            .where(
              (s) => s.runId == null && s.arrivedAt.isAtSameMomentAs(endedAt),
            )
            .firstOrNull;

  bool belongs(RunRecord record) {
    final stopId = record.event.stopId;
    if (middle.any((s) => s.id == stopId)) return true;
    if (start?.id == stopId) return record.event.isPickup;
    if (end?.id == stopId) return !record.event.isPickup;
    return false;
  }

  final route = [?start, ...middle, ?end];
  final legs = [
    for (var i = 0; i + 1 < route.length; i++)
      if (route[i].departedAt case final departedAt?)
        RunLeg(
          from: route[i],
          to: route[i + 1],
          empty: !_anyLoadedAt(cargos, departedAt),
        ),
  ];

  return RunView(
    number: number,
    run: run,
    start: start,
    middle: middle,
    end: end,
    records: records.where(belongs).toList(),
    legs: legs,
    nextStartedAt: next?.startedAt,
  );
}

/// [at]에 차에 실려 있던 물건이 있는지. 인수했고 아직 전체 인계 전이면 실려 있다.
/// 이 근무에 기록이 없는 물건(앞 근무에서 실려 온 채 건드리지 않은 것)은 모른다.
bool _anyLoadedAt(List<Cargo> cargos, DateTime at) {
  return cargos.any((cargo) {
    final pickup = cargo.events.where((e) => e.isPickup).firstOrNull;
    if (pickup == null || pickup.recordedAt.isAfter(at)) return false;
    final dropoff = cargo.events.where((e) => e.kind == 'dropoff').firstOrNull;
    return dropoff == null || dropoff.recordedAt.isAfter(at);
  });
}
