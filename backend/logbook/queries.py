"""운행 기록을 찾아주는 함수 모음. 데이터 바꾸지 않는다."""

from dataclasses import dataclass
from datetime import date, datetime

from django.db.models import (
    BooleanField,
    Case,
    Count,
    Exists,
    OuterRef,
    Prefetch,
    Q,
    QuerySet,
    Subquery,
    Sum,
    Value,
    When,
)
from django.db.models.functions import Coalesce

from logbook.models import Cargo, CargoEvent, CargoEventKind, Run, Shift, Stop
from logbook.permissions import can_view_all_logbook
from logbook.services import period_of, previous_period
from masters.models import Vehicle


def find_loaded_cargos(vehicle):
    """이 차에 실려 있는 물건. 이 차에서 인수했고, 전부 인계 기록이 없는 것."""
    events = CargoEvent.objects.filter(cargo=OuterRef("pk"))
    picked_up_here = events.filter(kind=CargoEventKind.PICKUP, stop__shift__vehicle=vehicle)
    dropped = events.filter(kind=CargoEventKind.DROPOFF)
    return Cargo.objects.filter(Exists(picked_up_here)).exclude(Exists(dropped))


def find_shift_cargos(shift):
    """이 근무의 정차에서 인수나 인계가 있었던 물건."""
    events = CargoEvent.objects.filter(cargo=OuterRef("pk"), stop__shift=shift)
    return Cargo.objects.filter(Exists(events))


def with_events(cargos):
    """물건 응답에 필요한 인수·인계 기록을 미리 한 번에 가져온다."""
    return cargos.prefetch_related(
        Prefetch("events", queryset=CargoEvent.objects.select_related("stop"))
    )


@dataclass(frozen=True)
class ShiftLogbook:
    """근무 하나의 운행 기록. 회차 목록·상세 화면이 한 번에 받는다."""

    shift: Shift
    runs: QuerySet[Run]
    stops: QuerySet[Stop]
    cargos: QuerySet[Cargo]


def find_shift_logbook(shift):
    """근무의 회차, 정차, 물건(인수·인계 기록 포함)."""
    return ShiftLogbook(
        shift=shift,
        runs=Run.objects.filter(shift=shift).order_by("started_at"),
        stops=with_base_mismatch(Stop.objects.filter(shift=shift)).order_by("arrived_at"),
        cargos=with_events(find_shift_cargos(shift)),
    )


def with_base_mismatch(stops):
    """정차마다 base_mismatch: 출발 기지(그 근무의 첫 기지 정차)와 다른 기지에 도착했는지.

    출발 기지 = 마감 기지는 운영 규칙이라 서버가 막지 않고 표시만 한다(ADR 0012).
    기지가 아닌 정차는 늘 False.
    """
    start_base = (
        Stop.objects.filter(shift=OuterRef("shift"), place__is_base=True)
        .order_by("arrived_at")
        .values("place")[:1]
    )
    return stops.annotate(
        base_mismatch=Case(
            When(Q(place__is_base=True) & ~Q(place=Subquery(start_base)), then=Value(True)),
            default=Value(False),
            output_field=BooleanField(),
        )
    )


ALL_DRIVERS = "all"


def find_visible_shifts(user):
    """볼 수 있는 근무. 모든 기사의 운행 기록 보기 권한이 있으면 전부, 없으면 자기 것만."""
    shifts = Shift.objects.all()
    if not can_view_all_logbook(user):
        shifts = shifts.filter(driver=user)
    return shifts


def find_shifts(user, *, driver=None, vehicle=None, month=None, only_open=False):
    """근무 목록. 회차 수, 인수·인계 수를 함께.

    driver: 없으면 자기 근무, ALL_DRIVERS면 모든 기사, id면 그 기사.
    month: 그 달 1일(date). 볼 수 있는 범위는 find_visible_shifts를 따른다.

    역방향 조인(runs__)으로 세면 삭제 표시된 행이 섞이고, 두 가지를 함께 조인하면
    행이 곱해진다. 그래서 각각 서브쿼리로 센다.
    """
    shifts = find_visible_shifts(user)
    if driver is None:
        shifts = shifts.filter(driver=user)
    elif driver != ALL_DRIVERS:
        shifts = shifts.filter(driver_id=driver)
    if vehicle is not None:
        shifts = shifts.filter(vehicle_id=vehicle)
    if month is not None:
        shifts = shifts.filter(work_date__year=month.year, work_date__month=month.month)
    if only_open:
        shifts = shifts.filter(ended_at__isnull=True)
    return _with_counts(shifts)


def find_adjacent_shifts(shift, shifts):
    """shifts 안에서 shift 바로 앞과 바로 뒤에 시작한 근무. 없으면 None."""
    others = shifts.exclude(pk=shift.pk)
    previous = others.filter(started_at__lt=shift.started_at).order_by("-started_at").first()
    following = others.filter(started_at__gt=shift.started_at).order_by("started_at").first()
    return previous, following


def _with_counts(shifts):
    """근무마다 회차 수(run_count), 인수·인계 수(cargo_event_count)를 붙인다."""
    runs = (
        Run.objects.filter(shift=OuterRef("pk")).values("shift").annotate(n=Count("pk")).values("n")
    )
    events = (
        CargoEvent.objects.filter(stop__shift=OuterRef("pk"))
        .values("stop__shift")
        .annotate(n=Count("pk"))
        .values("n")
    )
    return shifts.annotate(
        run_count=Coalesce(Subquery(runs), 0),
        cargo_event_count=Coalesce(Subquery(events), 0),
    )


def find_driver_cargos(user):
    """이 기사의 근무에서 인수나 인계가 있었던 물건."""
    events = CargoEvent.objects.filter(cargo=OuterRef("pk"), stop__shift__driver=user)
    return Cargo.objects.filter(Exists(events))


def find_vehicles_with_status():
    """차량 목록. 지금 근무 중인지(in_use), 마지막 근무의 종료 km(last_end_km)를 함께."""
    shifts = Shift.objects.filter(vehicle=OuterRef("pk"))
    last_ended = shifts.filter(end_km__isnull=False).order_by("-ended_at")
    return Vehicle.objects.annotate(
        in_use=Exists(shifts.filter(ended_at__isnull=True)),
        last_end_km=Subquery(last_ended.values("end_km")[:1]),
    )


@dataclass(frozen=True)
class PeriodTotal:
    """한 구간(근무 날짜 + 주간/야간)의 합계."""

    work_date: date
    shift_type: str
    run_count: int
    cargo_event_count: int
    product_lots: int


@dataclass(frozen=True)
class VehicleStatus:
    """차 한 대의 지금 상태. 근무 중이 아니면 shift는 None이고 last_shift가 있다."""

    vehicle: Vehicle
    shift: Shift | None
    run_count: int
    last_stop: Stop | None
    last_recorded_at: datetime | None
    loaded: QuerySet[Cargo]
    last_shift: Shift | None


@dataclass(frozen=True)
class Status:
    """현황 화면(설계서 13)이 한 번에 받는 것."""

    as_of: datetime
    period: PeriodTotal
    previous: PeriodTotal
    vehicles: list[VehicleStatus]


def find_status(now):
    """지금 구간과 바로 앞 구간의 합계, 사용 중인 차량마다의 상태."""
    work_date, shift_type = period_of(now)
    return Status(
        as_of=now,
        period=find_period_total(work_date, shift_type),
        previous=find_period_total(*previous_period(work_date, shift_type)),
        vehicles=[
            find_vehicle_status(vehicle)
            for vehicle in Vehicle.objects.filter(active=True).order_by("name")
        ],
    )


def find_period_total(work_date, shift_type):
    """그 구간 근무들의 회차 수, 인수·인계 수, 인수한 제품 LOT 합."""
    shifts = Shift.objects.filter(work_date=work_date, shift_type=shift_type)
    return PeriodTotal(
        work_date=work_date,
        shift_type=shift_type,
        run_count=Run.objects.filter(shift__in=shifts).count(),
        cargo_event_count=CargoEvent.objects.filter(stop__shift__in=shifts).count(),
        product_lots=find_product_lots(shifts),
    )


def find_picked_up_cargos(shifts):
    """이 근무들에서 인수한 물건."""
    pickups = CargoEvent.objects.filter(
        cargo=OuterRef("pk"), kind=CargoEventKind.PICKUP, stop__shift__in=shifts
    )
    return Cargo.objects.filter(Exists(pickups))


def find_product_lots(shifts):
    """이 근무들에서 인수한 제품의 LOT 합."""
    total = (
        find_picked_up_cargos(shifts)
        .filter(item_type__is_product=True)
        .aggregate(total=Sum("lot_count"))["total"]
    )
    return total or 0


def find_vehicle_status(vehicle):
    """차의 진행 중인 근무, 마지막 정차, 실린 물건. 근무가 없으면 마지막 근무."""
    shifts = Shift.objects.filter(vehicle=vehicle).select_related("driver")
    shift = shifts.filter(ended_at__isnull=True).first()
    loaded = with_events(find_loaded_cargos(vehicle))
    if shift is None:
        return VehicleStatus(
            vehicle=vehicle,
            shift=None,
            run_count=0,
            last_stop=None,
            last_recorded_at=None,
            loaded=loaded,
            last_shift=shifts.order_by("-started_at").first(),
        )
    last_stop = Stop.objects.filter(shift=shift).order_by("-arrived_at").first()
    return VehicleStatus(
        vehicle=vehicle,
        shift=shift,
        run_count=Run.objects.filter(shift=shift).count(),
        last_stop=last_stop,
        last_recorded_at=_last_recorded_at(shift, last_stop),
        loaded=loaded,
        last_shift=None,
    )


def _last_recorded_at(shift, last_stop):
    """근무에서 마지막으로 기록된 시각: 시작, 도착·출발, 인수·인계 중 가장 늦은 것."""
    last_event = (
        CargoEvent.objects.filter(stop__shift=shift)
        .order_by("-recorded_at")
        .values_list("recorded_at", flat=True)
        .first()
    )
    times = [shift.started_at, last_event]
    if last_stop is not None:
        times += [last_stop.arrived_at, last_stop.departed_at]
    return max(t for t in times if t is not None)
