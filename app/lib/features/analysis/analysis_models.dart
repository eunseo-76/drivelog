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

/// 기사 한 명의 숫자. 시간(분)은 끝난 근무만, 회차·인수·인계는 진행 중인 근무도.
class DriverRow {
  const DriverRow({
    required this.driverId,
    required this.driverName,
    required this.shiftCount,
    required this.dayShiftCount,
    required this.nightShiftCount,
    required this.workDays,
    required this.runCount,
    required this.cargoEventCount,
    required this.workMinutes,
    required this.driveMinutes,
    required this.emptyMinutes,
    required this.stayMinutes,
    required this.baseWaitMinutes,
  });

  final String driverId;
  final String driverName;
  final int shiftCount;
  final int dayShiftCount;
  final int nightShiftCount;
  final int workDays;
  final int runCount;
  final int cargoEventCount;
  final int workMinutes;
  final int driveMinutes;
  final int emptyMinutes;
  final int stayMinutes;
  final int baseWaitMinutes;

  /// 시간 나눔 4가지(분).
  ({int drive, int empty, int stay, int baseWait}) get time => (
    drive: driveMinutes,
    empty: emptyMinutes,
    stay: stayMinutes,
    baseWait: baseWaitMinutes,
  );

  factory DriverRow.fromJson(Map<String, dynamic> json) {
    final driver = json['driver'] as Map<String, dynamic>;
    return DriverRow(
      driverId: driver['id'] as String,
      driverName: driver['name'] as String,
      shiftCount: json['shift_count'] as int,
      dayShiftCount: json['day_shift_count'] as int,
      nightShiftCount: json['night_shift_count'] as int,
      workDays: json['work_days'] as int,
      runCount: json['run_count'] as int,
      cargoEventCount: json['cargo_event_count'] as int,
      workMinutes: json['work_minutes'] as int,
      driveMinutes: json['drive_minutes'] as int,
      emptyMinutes: json['empty_minutes'] as int,
      stayMinutes: json['stay_minutes'] as int,
      baseWaitMinutes: json['base_wait_minutes'] as int,
    );
  }
}

/// 차 한 대를 기사 한 명이 몬 km.
typedef DriverKm = ({
  String driverId,
  String driverName,
  int shiftCount,
  int km,
});

/// 차 한 대의 숫자. km는 끝난 근무의 계기판 km, 근무·회차는 진행 중인 근무도.
class VehicleRow {
  const VehicleRow({
    required this.vehicleId,
    required this.vehicleName,
    required this.km,
    required this.shiftCount,
    required this.workDays,
    required this.runCount,
    required this.drivers,
  });

  final String vehicleId;
  final String vehicleName;
  final int km;
  final int shiftCount;
  final int workDays;
  final int runCount;
  final List<DriverKm> drivers;

  factory VehicleRow.fromJson(Map<String, dynamic> json) => VehicleRow(
    vehicleId: (json['vehicle'] as Map<String, dynamic>)['id'] as String,
    vehicleName: (json['vehicle'] as Map<String, dynamic>)['name'] as String,
    km: json['km'] as int,
    shiftCount: json['shift_count'] as int,
    workDays: json['work_days'] as int,
    runCount: json['run_count'] as int,
    drivers: [
      for (final item in json['drivers'] as List)
        if (item case {
          'driver': final Map<String, dynamic> driver,
          'shift_count': final int shiftCount,
          'km': final int km,
        })
          (
            driverId: driver['id'] as String,
            driverName: driver['name'] as String,
            shiftCount: shiftCount,
            km: km,
          ),
    ],
  );
}

/// 출발지 → 도착지 하나의 옮긴 횟수(인계 횟수)와 내린 제품 LOT.
typedef PlaceCount = ({String placeName, int count, int lots});

/// 도착한 곳 하나와 출발지별 숫자.
typedef Destination = ({PlaceCount place, List<PlaceCount> origins});

/// 품목(공정) 한 줄. 수량 단위는 제품이면 LOT, 아니면 품목 단위.
typedef ItemRow = ({String name, int cargoEventCount, int qty, String unit});

/// 날짜 하나의 값. 그래프 막대 하나.
typedef DailyValue = ({DateTime date, int value});

PlaceCount _placeCount(Map<String, dynamic> json) => (
  placeName: (json['place'] as Map<String, dynamic>)['short_name'] as String,
  count: json['count'] as int,
  lots: json['lots'] as int,
);

/// 고객사 상세(`GET analysis/customers/<id>/`, 설계서 18).
class CustomerDetail {
  const CustomerDetail({
    required this.customer,
    required this.cargoEventCount,
    required this.productLots,
    required this.otherQty,
    required this.loadedMinutes,
    required this.daily,
    required this.destinations,
    required this.items,
  });

  final AnalysisCustomer customer;
  final int cargoEventCount;
  final int productLots;
  final List<({String item, String unit, int qty})> otherQty;
  final int loadedMinutes;
  final List<DailyValue> daily;
  final List<Destination> destinations;
  final List<ItemRow> items;

  factory CustomerDetail.fromJson(Map<String, dynamic> json) {
    final customer = json['customer'] as Map<String, dynamic>;
    return CustomerDetail(
      customer: (
        id: customer['id'] as String,
        name: customer['name'] as String,
        shortName: customer['short_name'] as String,
        color: customer['color'] as String,
      ),
      cargoEventCount: json['cargo_event_count'] as int,
      productLots: json['product_lots'] as int,
      otherQty: [
        for (final item in json['other_qty'] as List)
          if (item case {
            'item': final String name,
            'unit': final String unit,
            'qty': final int qty,
          })
            (item: name, unit: unit, qty: qty),
      ],
      loadedMinutes: json['loaded_minutes'] as int,
      daily: [
        for (final item in json['daily'] as List)
          if (item case {
            'date': final String date,
            'cargo_event_count': final int count,
          })
            (date: DateTime.parse(date), value: count),
      ],
      destinations: [
        for (final item in json['destinations'] as List)
          (
            place: _placeCount(item as Map<String, dynamic>),
            origins: [
              for (final origin in item['origins'] as List)
                _placeCount(origin as Map<String, dynamic>),
            ],
          ),
      ],
      items: [
        for (final item in json['items'] as List)
          if (item case {
            'name': final String name,
            'cargo_event_count': final int count,
            'qty': final int qty,
            'unit': final String unit,
          })
            (name: name, cargoEventCount: count, qty: qty, unit: unit),
      ],
    );
  }
}

/// 근무 날짜 하나의 회차, 인수·인계, 계기판 km.
typedef DailyCounts = ({
  DateTime date,
  int runCount,
  int cargoEventCount,
  int km,
});

/// 기사 상세의 근무 한 줄. km는 진행 중이면 null, handedOver는 물건 넘김.
class ShiftLine {
  const ShiftLine({
    required this.id,
    required this.workDate,
    required this.shiftType,
    required this.vehicleName,
    required this.startedAt,
    required this.endedAt,
    required this.runCount,
    required this.cargoEventCount,
    required this.km,
    required this.handedOver,
    required this.runs,
  });

  final String id;
  final DateTime workDate;
  final String shiftType;
  final String vehicleName;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int runCount;
  final int cargoEventCount;
  final int? km;
  final bool handedOver;
  final List<({DateTime start, DateTime? end})> runs;

  factory ShiftLine.fromJson(Map<String, dynamic> json) {
    DateTime? at(Object? value) =>
        value is String ? DateTime.parse(value) : null;
    return ShiftLine(
      id: json['id'] as String,
      workDate: DateTime.parse(json['work_date'] as String),
      shiftType: json['shift_type'] as String,
      vehicleName: (json['vehicle'] as Map<String, dynamic>)['name'] as String,
      startedAt: DateTime.parse(json['started_at'] as String),
      endedAt: at(json['ended_at']),
      runCount: json['run_count'] as int,
      cargoEventCount: json['cargo_event_count'] as int,
      km: json['km'] as int?,
      handedOver: json['handed_over'] as bool,
      runs: [
        for (final run in json['runs'] as List)
          if (run case {'started_at': final String start})
            (start: DateTime.parse(start), end: at(run['ended_at'])),
      ],
    );
  }
}

/// 기사 상세(`GET analysis/drivers/<id>/`, 설계서 21): 기사 탭 숫자 + km, 날짜별, 근무 목록(최근 순).
class DriverDetail {
  const DriverDetail({
    required this.row,
    required this.km,
    required this.daily,
    required this.shifts,
  });

  final DriverRow row;
  final int km;
  final List<DailyCounts> daily;
  final List<ShiftLine> shifts;

  factory DriverDetail.fromJson(Map<String, dynamic> json) => DriverDetail(
    row: DriverRow.fromJson(json),
    km: json['km'] as int,
    daily: [
      for (final item in json['daily'] as List)
        if (item case {
          'date': final String date,
          'run_count': final int runs,
          'cargo_event_count': final int events,
          'km': final int km,
        })
          (
            date: DateTime.parse(date),
            runCount: runs,
            cargoEventCount: events,
            km: km,
          ),
    ],
    shifts: [
      for (final item in json['shifts'] as List)
        ShiftLine.fromJson(item as Map<String, dynamic>),
    ],
  );
}

/// 운행기록부 한 줄: 근무 하나의 계기판 km. 진행 중이면 endKm·km는 null.
class OdometerLine {
  const OdometerLine({
    required this.shiftId,
    required this.workDate,
    required this.shiftType,
    required this.driverId,
    required this.driverName,
    required this.startKm,
    required this.endKm,
    required this.km,
  });

  final String shiftId;
  final DateTime workDate;
  final String shiftType;
  final String driverId;
  final String driverName;
  final int startKm;
  final int? endKm;
  final int? km;

  factory OdometerLine.fromJson(Map<String, dynamic> json) {
    final driver = json['driver'] as Map<String, dynamic>;
    return OdometerLine(
      shiftId: json['id'] as String,
      workDate: DateTime.parse(json['work_date'] as String),
      shiftType: json['shift_type'] as String,
      driverId: driver['id'] as String,
      driverName: driver['name'] as String,
      startKm: json['start_km'] as int,
      endKm: json['end_km'] as int?,
      km: json['km'] as int?,
    );
  }
}

/// 차량 상세(`GET analysis/vehicles/<id>/`, 설계서 22): 차량 탭 숫자 + 근무 시간과 나눔, 날짜별 km, 운행기록부(최근 순).
class VehicleDetail {
  const VehicleDetail({
    required this.row,
    required this.workMinutes,
    required this.time,
    required this.dailyKm,
    required this.logbook,
  });

  final VehicleRow row;
  final int workMinutes;
  final ({int drive, int empty, int stay, int baseWait}) time;
  final Map<DateTime, int> dailyKm;
  final List<OdometerLine> logbook;

  factory VehicleDetail.fromJson(Map<String, dynamic> json) => VehicleDetail(
    row: VehicleRow.fromJson(json),
    workMinutes: json['work_minutes'] as int,
    time: (
      drive: json['drive_minutes'] as int,
      empty: json['empty_minutes'] as int,
      stay: json['stay_minutes'] as int,
      baseWait: json['base_wait_minutes'] as int,
    ),
    dailyKm: {
      for (final item in json['daily'] as List)
        if (item case {'date': final String date, 'km': final int km})
          DateTime.parse(date): km,
    },
    logbook: [
      for (final item in json['logbook'] as List)
        OdometerLine.fromJson(item as Map<String, dynamic>),
    ],
  );
}
