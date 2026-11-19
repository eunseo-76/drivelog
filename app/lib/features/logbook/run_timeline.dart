import 'package:drivelog/features/cargo/cargo_models.dart';
import 'package:drivelog/features/logbook/logbook_models.dart';
import 'package:drivelog/features/shift/shift_models.dart';

/// 인수·인계 기록 하나와 그 물건.
typedef RunRecord = ({Cargo cargo, CargoEvent event});

/// 회차 하나를 화면에 그릴 수 있게 모은 것.
class RunView {
  const RunView({
    required this.number,
    required this.run,
    required this.stops,
    required this.records,
    required this.gapToNext,
  });

  /// 1부터
  final int number;
  final Run run;

  /// 출발 기지 + 회차 정차 + 돌아온 기지
  final List<Stop> stops;

  /// 이 회차의 인수·인계 (시각 순)
  final List<RunRecord> records;

  /// 다음 회차 시작까지. 마지막 회차이거나 진행 중이면 null
  final Duration? gapToNext;

  bool get isOpen => run.endedAt == null;

  /// 공차 회차
  bool get isEmpty => records.isEmpty;

  Duration? get duration => run.endedAt?.difference(run.startedAt);

  /// 이 회차에서 인수·인계한 물건 (중복 없이, 처음 기록된 순)
  List<Cargo> get cargos {
    final seen = <String>{};
    return [
      for (final record in records)
        if (seen.add(record.cargo.id)) record.cargo,
    ];
  }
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

  return RunView(
    number: number,
    run: run,
    stops: [?start, ...middle, ?end],
    records: records.where(belongs).toList(),
    gapToNext: endedAt == null || next == null
        ? null
        : next.startedAt.difference(endedAt),
  );
}
