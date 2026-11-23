"""분석 화면(설계서 14~17)의 집계. 데이터를 바꾸지 않는다."""

from collections import Counter
from dataclasses import dataclass, field
from datetime import date

from django.db.models import Count, Exists, OuterRef, Sum

from logbook.models import CargoEvent, CargoEventKind, Run, Shift, ShiftType, Stop
from logbook.queries import find_picked_up_cargos, find_product_lots
from masters.models import Customer, Place, Vehicle

TOP_ITEMS = 3


@dataclass(frozen=True)
class AnalysisFilter:
    """분석 조건: 근무 날짜 범위(야간은 시작한 날), 차량(없으면 전체)."""

    start: date
    end: date
    vehicle: Vehicle | None = None


def find_period_shifts(f):
    """조건에 맞는 근무."""
    shifts = Shift.objects.filter(work_date__range=(f.start, f.end))
    if f.vehicle is not None:
        shifts = shifts.filter(vehicle=f.vehicle)
    return shifts


@dataclass(frozen=True)
class AnalysisSummary:
    """위쪽 숫자 칸: 회차, 근무한 날, 인수·인계, 제품 LOT."""

    run_count: int
    work_days: int
    cargo_event_count: int
    product_lots: int


@dataclass(frozen=True)
class CustomerRow:
    """고객사 한 곳의 숫자. 다른 고객사와 더하거나 비율로 쓰지 않는다."""

    customer: Customer
    cargo_event_count: int
    product_lots: int
    top_items: list[tuple[str, int]]
    cargo_count: int
    visit_count: int


@dataclass(frozen=True)
class CustomerAnalysis:
    """고객사 탭(설계서 14)."""

    summary: AnalysisSummary
    customers: list[CustomerRow]


def find_summary(shifts):
    """근무들의 회차 수, 근무한 날 수, 인수·인계 수, 제품 LOT."""
    return AnalysisSummary(
        run_count=Run.objects.filter(shift__in=shifts).count(),
        work_days=shifts.values("work_date").distinct().count(),
        cargo_event_count=CargoEvent.objects.filter(stop__shift__in=shifts).count(),
        product_lots=find_product_lots(shifts),
    )


def find_customer_analysis(f):
    """고객사별 인수·인계, 제품 LOT, 많이 실은 품목·공정, 맡긴 물건, 거래처 방문. 인수·인계 많은 순."""
    shifts = find_period_shifts(f)
    events = dict(
        CargoEvent.objects.filter(stop__shift__in=shifts)
        .values_list("cargo__customer")
        .annotate(n=Count("pk"))
    )
    cargos = find_picked_up_cargos(shifts)
    lots = dict(
        cargos.filter(item_type__is_product=True)
        .values_list("customer")
        .annotate(n=Sum("lot_count"))
    )
    items = _items_by_customer(cargos)
    rows = [
        CustomerRow(
            customer=customer,
            cargo_event_count=events.get(customer.pk, 0),
            product_lots=lots.get(customer.pk) or 0,
            top_items=items.get(customer.pk, Counter()).most_common(TOP_ITEMS),
            cargo_count=sum(items.get(customer.pk, Counter()).values()),
            visit_count=_visit_count(shifts, customer),
        )
        for customer in Customer.objects.filter(pk__in=events.keys())
    ]
    rows.sort(key=lambda row: row.cargo_event_count, reverse=True)
    return CustomerAnalysis(summary=find_summary(shifts), customers=rows)


def _items_by_customer(cargos):
    """고객사별 물건 수를 품목·공정 이름으로 센다. 공정이 있으면 공정, 없으면 품목."""
    counts = {}
    rows = cargos.values_list("customer", "item_type__name", "process__name")
    for customer_id, item_name, process_name in rows:
        counts.setdefault(customer_id, Counter())[process_name or item_name] += 1
    return counts


def _visit_count(shifts, customer):
    """이 고객사 물건을 싣거나 내리러 기지 아닌 거래처에 들른 정차 수."""
    handled_here = CargoEvent.objects.filter(stop=OuterRef("pk"), cargo__customer=customer)
    return (
        Stop.objects.filter(shift__in=shifts, place__is_base=False)
        .filter(Exists(handled_here))
        .count()
    )


@dataclass
class TimeBreakdown:
    """근무 시간을 나눈 것(초): 주행(실린 물건 있는 구간), 공차, 체류(기지 아닌 곳), 기지 대기."""

    drive: float = 0
    empty: float = 0
    stay: float = 0
    base_wait: float = 0

    def add(self, other):
        self.drive += other.drive
        self.empty += other.empty
        self.stay += other.stay
        self.base_wait += other.base_wait


@dataclass
class DriverRow:
    """기사 한 명의 숫자. 시간은 끝난 근무만, 회차·인수·인계는 진행 중인 근무도 센다."""

    driver: object
    shift_count: int = 0
    day_shift_count: int = 0
    night_shift_count: int = 0
    work_days: int = 0
    run_count: int = 0
    cargo_event_count: int = 0
    work_seconds: float = 0
    time: TimeBreakdown = field(default_factory=TimeBreakdown)

    def add_shift(self, shift, loaded=None):
        """근무 하나를 더한다. 근무한 날·회차·인수·인계는 따로 센다."""
        self.shift_count += 1
        if shift.shift_type == ShiftType.DAY:
            self.day_shift_count += 1
        else:
            self.night_shift_count += 1
        if shift.ended_at is not None:
            self.work_seconds += (shift.ended_at - shift.started_at).total_seconds()
            self.time.add(find_time_breakdown(shift, loaded))


def find_driver_analysis(f):
    """기사별 근무 시간과 그 나눔, 근무한 날, 회차, 인수·인계. 근무 시간 많은 순."""
    shifts = find_period_shifts(f).select_related("driver", "vehicle")
    runs = dict(
        Run.objects.filter(shift__in=shifts).values_list("shift__driver").annotate(n=Count("pk"))
    )
    events = dict(
        CargoEvent.objects.filter(stop__shift__in=shifts)
        .values_list("stop__shift__driver")
        .annotate(n=Count("pk"))
    )
    rows = {}
    days = {}
    for shift in shifts:
        row = rows.setdefault(shift.driver_id, DriverRow(driver=shift.driver))
        row.add_shift(shift)
        days.setdefault(shift.driver_id, set()).add(shift.work_date)
    for driver_id, row in rows.items():
        row.work_days = len(days[driver_id])
        row.run_count = runs.get(driver_id, 0)
        row.cargo_event_count = events.get(driver_id, 0)
    return sorted(rows.values(), key=lambda row: row.work_seconds, reverse=True)


def find_time_breakdown(shift, loaded=None):
    """끝난 근무 하나의 시간을 주행·공차·체류·기지 대기로 나눈다.

    첫 정차 전은 기지에서 시작하므로 기지 대기. 실린 물건은 앞 근무에서 넘어온 것도 본다.
    loaded는 미리 구한 _loaded_windows가 있으면 넘긴다.
    """
    if loaded is None:
        loaded = _loaded_windows(shift)
    result = TimeBreakdown()
    for kind, start, end in _segments(shift):
        seconds = _seconds(start, end)
        if kind == _BASE_WAIT:
            result.base_wait += seconds
        elif kind == _STAY:
            result.stay += seconds
        elif _is_loaded(loaded, start):
            result.drive += seconds
        else:
            result.empty += seconds
    return result


def _loaded_seconds(shift, customer):
    """끝난 근무 하나에서 이 고객사 물건이 실린 채 달린 시간(초). 다른 고객사와 같이 실려도 센다."""
    loaded = _loaded_windows(shift, customer)
    return sum(
        _seconds(start, end)
        for kind, start, end in _segments(shift)
        if kind == _MOVE and _is_loaded(loaded, start)
    )


_BASE_WAIT, _STAY, _MOVE = "base_wait", "stay", "move"


def _segments(shift):
    """끝난 근무를 시간순 조각 (종류, 시작, 끝)으로 나눈다. 첫 정차 전은 기지 대기."""
    previous = shift.started_at
    moving = False
    stops = Stop.objects.filter(shift=shift).select_related("place").order_by("arrived_at")
    for stop in stops:
        yield (_MOVE if moving else _BASE_WAIT), previous, stop.arrived_at
        departed = stop.departed_at or shift.ended_at
        yield (_BASE_WAIT if stop.place.is_base else _STAY), stop.arrived_at, departed
        previous, moving = departed, True
    yield (_MOVE if moving else _BASE_WAIT), previous, shift.ended_at


def _seconds(start, end):
    return max((end - start).total_seconds(), 0)


def _loaded_windows(shift, customer=None):
    """이 근무 동안 차에 실려 있던 물건(고객사를 주면 그 고객사 것만)의 (인수 시각, 전부 인계 시각 또는 None)."""
    dropped_before = CargoEvent.objects.filter(
        cargo=OuterRef("cargo"),
        kind=CargoEventKind.DROPOFF,
        recorded_at__lte=shift.started_at,
    )
    pickups = CargoEvent.objects.filter(
        kind=CargoEventKind.PICKUP,
        stop__shift__vehicle=shift.vehicle_id,
        recorded_at__lt=shift.ended_at,
    ).exclude(Exists(dropped_before))
    if customer is not None:
        pickups = pickups.filter(cargo__customer=customer)
    picked = dict(pickups.values_list("cargo", "recorded_at"))
    dropped = dict(
        CargoEvent.objects.filter(cargo__in=picked.keys(), kind=CargoEventKind.DROPOFF).values_list(
            "cargo", "recorded_at"
        )
    )
    return [(at, dropped.get(cargo)) for cargo, at in picked.items()]


def _is_loaded(windows, at):
    """그 시각에 실린 물건이 하나라도 있었나."""
    return any(start <= at and (end is None or end > at) for start, end in windows)


@dataclass
class DriverKm:
    """차 한 대를 기사 한 명이 몬 근무 수와 km."""

    driver: object
    km: int = 0
    shift_count: int = 0


@dataclass
class VehicleRow:
    """차 한 대의 숫자. km는 끝난 근무의 계기판 km(종료 − 시작), 근무·회차는 진행 중인 근무도 센다."""

    vehicle: Vehicle
    km: int = 0
    shift_count: int = 0
    work_days: int = 0
    run_count: int = 0
    drivers: list[DriverKm] = field(default_factory=list)


def find_vehicle_analysis(f):
    """차량별 계기판 km와 기사별 km, 근무한 날, 근무, 회차. km 많은 순, 기사도 km 많은 순."""
    shifts = find_period_shifts(f).select_related("driver", "vehicle")
    runs = dict(
        Run.objects.filter(shift__in=shifts).values_list("shift__vehicle").annotate(n=Count("pk"))
    )
    rows = {}
    days = {}
    by_driver = {}
    for shift in shifts:
        row = rows.setdefault(shift.vehicle_id, VehicleRow(vehicle=shift.vehicle))
        row.shift_count += 1
        days.setdefault(shift.vehicle_id, set()).add(shift.work_date)
        driver_km = by_driver.setdefault(shift.vehicle_id, {}).setdefault(
            shift.driver_id, DriverKm(driver=shift.driver)
        )
        driver_km.shift_count += 1
        if shift.ended_at is not None and shift.end_km is not None:
            km = shift.end_km - shift.start_km
            row.km += km
            driver_km.km += km
    for vehicle_id, row in rows.items():
        row.work_days = len(days[vehicle_id])
        row.run_count = runs.get(vehicle_id, 0)
        row.drivers = sorted(by_driver[vehicle_id].values(), key=lambda d: d.km, reverse=True)
    return sorted(rows.values(), key=lambda row: row.km, reverse=True)


DROPOFF_KINDS = [CargoEventKind.DROPOFF, CargoEventKind.PARTIAL_DROPOFF]


@dataclass
class Route:
    """출발지 → 도착지 하나의 옮긴 횟수(인계 횟수)와 그때 내린 제품 LOT."""

    place: Place
    count: int = 0
    lots: int = 0


@dataclass
class Destination(Route):
    """도착한 곳 하나. origins는 출발지별, 옮긴 횟수 많은 순."""

    origins: list[Route] = field(default_factory=list)


@dataclass(frozen=True)
class ItemRow:
    """품목(공정) 한 줄: 인수·인계 수와 수량(제품은 LOT, 그 밖은 품목 단위)."""

    name: str
    cargo_event_count: int
    qty: int
    unit: str


@dataclass(frozen=True)
class CustomerDetail:
    """고객사 상세(설계서 18): 요약 + 보낸 곳·품목."""

    customer: Customer
    cargo_event_count: int
    product_lots: int
    other_qty: list[tuple[str, str, int]]
    loaded_seconds: float
    daily: list[tuple[date, int]]
    destinations: list[Destination]
    items: list[ItemRow]


def find_customer_detail(f, customer):
    """한 고객사의 인수·인계, 수량, 싣고 달린 시간, 날짜별 인수·인계, 도착한 곳, 품목·공정별 숫자."""
    shifts = find_period_shifts(f)
    events = CargoEvent.objects.filter(stop__shift__in=shifts, cargo__customer=customer)
    cargos = find_picked_up_cargos(shifts).filter(customer=customer)
    lots = cargos.filter(item_type__is_product=True).aggregate(n=Sum("lot_count"))["n"]
    other_qty = (
        cargos.filter(item_type__is_product=False, qty__isnull=False)
        .values_list("item_type__name", "item_type__unit")
        .annotate(n=Sum("qty"))
        .order_by("-n")
    )
    daily = (
        events.values_list("stop__shift__work_date")
        .annotate(n=Count("pk"))
        .order_by("stop__shift__work_date")
    )
    ended = shifts.filter(ended_at__isnull=False)
    return CustomerDetail(
        customer=customer,
        cargo_event_count=events.count(),
        product_lots=lots or 0,
        other_qty=list(other_qty),
        loaded_seconds=sum(_loaded_seconds(shift, customer) for shift in ended),
        daily=list(daily),
        destinations=_destinations(events.filter(kind__in=DROPOFF_KINDS)),
        items=_item_rows(events, cargos),
    )


def _destinations(dropoffs):
    """인계마다 출발지(인수한 곳) → 도착지(인계한 곳)로 묶는다. 많이 옮긴 곳 순."""
    dropoffs = list(dropoffs.select_related("stop__place", "cargo__item_type"))
    cargo_ids = {event.cargo_id for event in dropoffs}
    origin_of = dict(
        CargoEvent.objects.filter(cargo__in=cargo_ids, kind=CargoEventKind.PICKUP).values_list(
            "cargo", "stop__place"
        )
    )
    partial_lots = dict(
        CargoEvent.objects.filter(cargo__in=cargo_ids, kind=CargoEventKind.PARTIAL_DROPOFF)
        .values_list("cargo")
        .annotate(n=Sum("lot_count"))
    )
    places = Place.objects.in_bulk(set(origin_of.values()))
    found = {}
    for event in dropoffs:
        lots = _dropped_lots(event, partial_lots.get(event.cargo_id) or 0)
        destination = found.setdefault(event.stop.place_id, Destination(place=event.stop.place))
        destination.count += 1
        destination.lots += lots
        origin_id = origin_of.get(event.cargo_id)
        if origin_id is None:
            continue
        origin = next((r for r in destination.origins if r.place.pk == origin_id), None)
        if origin is None:
            origin = Route(place=places[origin_id])
            destination.origins.append(origin)
        origin.count += 1
        origin.lots += lots
    rows = sorted(found.values(), key=lambda d: d.count, reverse=True)
    for row in rows:
        row.origins.sort(key=lambda r: r.count, reverse=True)
    return rows


def _dropped_lots(event, partial_total):
    """이 인계로 내린 제품 LOT. 일부 인계는 적힌 값, 전부 인계는 남은 LOT."""
    cargo = event.cargo
    if not cargo.item_type.is_product:
        return 0
    if event.kind == CargoEventKind.PARTIAL_DROPOFF:
        return event.lot_count or 0
    return max((cargo.lot_count or 0) - partial_total, 0)


def _item_name(item, process, is_product):
    """제품은 '제품 (HE)', 공정이 없으면 '제품 (기타)'. 그 밖은 품목 이름."""
    return f"{item} ({process or '기타'})" if is_product else item


def _item_rows(events, cargos):
    """품목(공정)별 인수·인계 수와 수량. 인수·인계 많은 순."""
    keys = ("item_type__name", "process__name", "item_type__is_product")
    counts = Counter(_item_name(*row) for row in events.values_list(*(f"cargo__{k}" for k in keys)))
    qty = Counter()
    units = {}
    rows = cargos.values_list(*keys, "item_type__unit", "lot_count", "qty")
    for item, process, is_product, unit, lot_count, amount in rows:
        key = _item_name(item, process, is_product)
        units[key] = "LOT" if is_product else unit
        qty[key] += (lot_count if is_product else amount) or 0
    return [
        ItemRow(name=key, cargo_event_count=count, qty=qty[key], unit=units.get(key, ""))
        for key, count in counts.most_common()
    ]


def _odometer_km(shift):
    """끝난 근무의 계기판 km. 진행 중이면 None."""
    if shift.ended_at is None or shift.end_km is None:
        return None
    return shift.end_km - shift.start_km


@dataclass
class DailyCounts:
    """근무 날짜 하나의 회차, 인수·인계, 계기판 km."""

    run_count: int = 0
    cargo_event_count: int = 0
    km: int = 0


@dataclass(frozen=True)
class ShiftLine:
    """기사 상세의 근무 한 줄. runs는 회차 (시작, 끝) 목록, handed_over는 물건 넘김."""

    shift: Shift
    run_count: int
    cargo_event_count: int
    km: int | None
    handed_over: bool
    runs: list


@dataclass
class DriverDetail(DriverRow):
    """기사 상세(설계서 21): 기사 탭 숫자 + km, 날짜별, 근무 목록(최근 순)."""

    km: int = 0
    daily: dict = field(default_factory=dict)
    shifts: list[ShiftLine] = field(default_factory=list)


def find_driver_detail(f, driver):
    """한 기사의 근무 시간과 나눔, km, 날짜별 회차·인수·인계·km, 근무 목록."""
    shifts = list(
        find_period_shifts(f)
        .filter(driver=driver)
        .select_related("vehicle")
        .order_by("-started_at")
    )
    runs = {}
    for run in Run.objects.filter(shift__in=shifts).order_by("started_at"):
        runs.setdefault(run.shift_id, []).append((run.started_at, run.ended_at))
    events = dict(
        CargoEvent.objects.filter(stop__shift__in=shifts)
        .values_list("stop__shift")
        .annotate(n=Count("pk"))
    )
    detail = DriverDetail(driver=driver)
    for shift in shifts:
        loaded = _loaded_windows(shift) if shift.ended_at is not None else None
        detail.add_shift(shift, loaded)
        km = _odometer_km(shift)
        run_count = len(runs.get(shift.pk, []))
        event_count = events.get(shift.pk, 0)
        day = detail.daily.setdefault(shift.work_date, DailyCounts())
        day.run_count += run_count
        day.cargo_event_count += event_count
        day.km += km or 0
        detail.km += km or 0
        detail.shifts.append(
            ShiftLine(
                shift=shift,
                run_count=run_count,
                cargo_event_count=event_count,
                km=km,
                handed_over=loaded is not None and _is_loaded(loaded, shift.ended_at),
                runs=runs.get(shift.pk, []),
            )
        )
    detail.work_days = len(detail.daily)
    detail.run_count = sum(d.run_count for d in detail.daily.values())
    detail.cargo_event_count = sum(d.cargo_event_count for d in detail.daily.values())
    return detail


@dataclass
class VehicleDetail(VehicleRow):
    """차량 상세(설계서 22): 차량 탭 숫자 + 근무 시간과 나눔, 날짜별 km, 운행기록부(최근 순)."""

    work_seconds: float = 0
    time: TimeBreakdown = field(default_factory=TimeBreakdown)
    daily_km: dict = field(default_factory=dict)
    shifts: list[Shift] = field(default_factory=list)


def find_vehicle_detail(f, vehicle):
    """한 차량의 계기판 km, 기사별 근무·km, 근무 시간과 나눔, 날짜별 km, 운행기록부."""
    shifts = list(
        find_period_shifts(f)
        .filter(vehicle=vehicle)
        .select_related("driver")
        .order_by("-started_at")
    )
    detail = VehicleDetail(
        vehicle=vehicle,
        run_count=Run.objects.filter(shift__in=shifts).count(),
        shifts=shifts,
    )
    drivers = {}
    days = set()
    for shift in shifts:
        detail.shift_count += 1
        days.add(shift.work_date)
        driver_km = drivers.setdefault(shift.driver_id, DriverKm(driver=shift.driver))
        driver_km.shift_count += 1
        km = _odometer_km(shift) or 0
        detail.km += km
        driver_km.km += km
        detail.daily_km[shift.work_date] = detail.daily_km.get(shift.work_date, 0) + km
        if shift.ended_at is not None:
            detail.work_seconds += (shift.ended_at - shift.started_at).total_seconds()
            detail.time.add(find_time_breakdown(shift))
    detail.work_days = len(days)
    detail.drivers = sorted(drivers.values(), key=lambda d: d.km, reverse=True)
    return detail
