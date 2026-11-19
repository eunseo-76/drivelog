"""운행 기록을 찾아주는 함수 모음. 데이터 바꾸지 않는다."""

from dataclasses import dataclass

from django.db.models import Count, Exists, OuterRef, Prefetch, QuerySet, Subquery
from django.db.models.functions import Coalesce

from logbook.models import Cargo, CargoEvent, CargoEventKind, Run, Shift, Stop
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
        stops=Stop.objects.filter(shift=shift).order_by("arrived_at"),
        cargos=with_events(find_shift_cargos(shift)),
    )


def find_driver_shifts(user, *, month=None):
    """기사의 근무 목록. 회차 수, 인수·인계 수를 함께. month는 그 달 1일(date).

    역방향 조인(runs__)으로 세면 삭제 표시된 행이 섞이고, 두 가지를 함께 조인하면
    행이 곱해진다. 그래서 각각 서브쿼리로 센다.
    """
    runs = (
        Run.objects.filter(shift=OuterRef("pk")).values("shift").annotate(n=Count("pk")).values("n")
    )
    events = (
        CargoEvent.objects.filter(stop__shift=OuterRef("pk"))
        .values("stop__shift")
        .annotate(n=Count("pk"))
        .values("n")
    )
    shifts = Shift.objects.filter(driver=user).annotate(
        run_count=Coalesce(Subquery(runs), 0),
        cargo_event_count=Coalesce(Subquery(events), 0),
    )
    if month is not None:
        shifts = shifts.filter(work_date__year=month.year, work_date__month=month.month)
    return shifts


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
