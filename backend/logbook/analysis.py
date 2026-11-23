"""분석 화면(설계서 14~17)의 집계. 데이터를 바꾸지 않는다."""

from collections import Counter
from dataclasses import dataclass, field
from datetime import date

from django.db.models import Count, Exists, OuterRef, Sum

from logbook.models import CargoEvent, CargoEventKind, Run, Shift, ShiftType, Stop
from logbook.queries import find_picked_up_cargos, find_product_lots
from masters.models import Customer, Vehicle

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
        row.shift_count += 1
        if shift.shift_type == ShiftType.DAY:
            row.day_shift_count += 1
        else:
            row.night_shift_count += 1
        days.setdefault(shift.driver_id, set()).add(shift.work_date)
        if shift.ended_at is not None:
            row.work_seconds += (shift.ended_at - shift.started_at).total_seconds()
            row.time.add(find_time_breakdown(shift))
    for driver_id, row in rows.items():
        row.work_days = len(days[driver_id])
        row.run_count = runs.get(driver_id, 0)
        row.cargo_event_count = events.get(driver_id, 0)
    return sorted(rows.values(), key=lambda row: row.work_seconds, reverse=True)


def find_time_breakdown(shift):
    """끝난 근무 하나의 시간을 주행·공차·체류·기지 대기로 나눈다.

    첫 정차 전은 기지에서 시작하므로 기지 대기. 실린 물건은 앞 근무에서 넘어온 것도 본다.
    """
    loaded = _loaded_windows(shift)
    result = TimeBreakdown()
    stops = Stop.objects.filter(shift=shift).select_related("place").order_by("arrived_at")
    moving_since = None
    previous = shift.started_at
    for stop in stops:
        gap = _seconds(previous, stop.arrived_at)
        if moving_since is None:
            result.base_wait += gap
        elif _is_loaded(loaded, moving_since):
            result.drive += gap
        else:
            result.empty += gap
        departed = stop.departed_at or shift.ended_at
        stay = _seconds(stop.arrived_at, departed)
        if stop.place.is_base:
            result.base_wait += stay
        else:
            result.stay += stay
        moving_since = previous = departed
    tail = _seconds(previous, shift.ended_at)
    if moving_since is None:
        result.base_wait += tail
    elif _is_loaded(loaded, moving_since):
        result.drive += tail
    else:
        result.empty += tail
    return result


def _seconds(start, end):
    return max((end - start).total_seconds(), 0)


def _loaded_windows(shift):
    """이 근무 동안 차에 실려 있던 물건의 (인수 시각, 전부 인계 시각 또는 None)."""
    dropped_before = CargoEvent.objects.filter(
        cargo=OuterRef("cargo"),
        kind=CargoEventKind.DROPOFF,
        recorded_at__lte=shift.started_at,
    )
    picked = dict(
        CargoEvent.objects.filter(
            kind=CargoEventKind.PICKUP,
            stop__shift__vehicle=shift.vehicle_id,
            recorded_at__lt=shift.ended_at,
        )
        .exclude(Exists(dropped_before))
        .values_list("cargo", "recorded_at")
    )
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
    """차 한 대를 기사 한 명이 몬 km."""

    driver: object
    km: int = 0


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
        if shift.ended_at is not None and shift.end_km is not None:
            km = shift.end_km - shift.start_km
            row.km += km
            driver_km.km += km
    for vehicle_id, row in rows.items():
        row.work_days = len(days[vehicle_id])
        row.run_count = runs.get(vehicle_id, 0)
        row.drivers = sorted(by_driver[vehicle_id].values(), key=lambda d: d.km, reverse=True)
    return sorted(rows.values(), key=lambda row: row.km, reverse=True)
