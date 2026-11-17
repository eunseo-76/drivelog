"""운행 기록을 찾아주는 함수 모음. 데이터 바꾸지 않는다."""

from django.db.models import Exists, OuterRef, Subquery

from logbook.models import Cargo, CargoEvent, CargoEventKind, Shift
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
