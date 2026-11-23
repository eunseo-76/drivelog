from datetime import date

import pytest
from django.contrib.auth.models import Group, Permission
from rest_framework.test import APIClient

from logbook.models import (
    ArriveSource,
    Cargo,
    CargoEvent,
    CargoEventKind,
    DepartSource,
    Run,
    ShiftType,
    Stop,
)
from logbook.queries import find_period_total, find_vehicle_status
from logbook.services import period_of, previous_period
from logbook.tests.conftest import at
from masters.models import Customer, ItemType, Place, Vehicle


def _client(user):
    client = APIClient()
    client.force_authenticate(user)
    return client


@pytest.fixture
def viewer(django_user_model):
    user = django_user_model.objects.create_user(username="박뷰어", password="test")
    group = Group.objects.create(name="viewer")
    group.permissions.add(Permission.objects.get(codename="view_status"))
    user.groups.add(group)
    return user


@pytest.fixture
def at_place(driver):
    """근무에 정차와 물건 인수 기록을 남기는 함수."""
    customer = Customer.objects.create(name="케이프린트", short_name="KP", color="orange")
    product = ItemType.objects.create(name="제품", unit="PNL", is_product=True)
    place = Place.objects.create(name="티엘비", short_name="TLB")

    def _record(shift, arrived_at, lots, departed_at=None):
        stop = Stop.objects.create(
            shift=shift,
            place=place,
            arrive_source=ArriveSource.MANUAL,
            arrived_at=arrived_at,
            departed_at=departed_at,
            depart_source=DepartSource.BUTTON if departed_at else "",
            created_by=driver,
        )
        cargo = Cargo.objects.create(
            customer=customer, item_type=product, lot_count=lots, created_by=driver
        )
        CargoEvent.objects.create(
            cargo=cargo,
            stop=stop,
            kind=CargoEventKind.PICKUP,
            recorded_at=arrived_at,
            created_by=driver,
        )
        return stop

    return _record


@pytest.mark.django_db
@pytest.mark.parametrize(
    ("now", "expected"),
    [
        (at(10), (date(2026, 10, 15), ShiftType.DAY)),
        (at(22), (date(2026, 10, 15), ShiftType.NIGHT)),
        (at(2, day=16), (date(2026, 10, 15), ShiftType.NIGHT)),
    ],
)
def test_구간은_야간이면_시작한_날(now, expected):
    assert period_of(now) == expected


def test_앞_구간():
    assert previous_period(date(2026, 10, 15), ShiftType.NIGHT) == (
        date(2026, 10, 15),
        ShiftType.DAY,
    )
    assert previous_period(date(2026, 10, 15), ShiftType.DAY) == (
        date(2026, 10, 14),
        ShiftType.NIGHT,
    )


@pytest.mark.django_db
def test_구간_합계(make_shift, driver, at_place):
    shift = make_shift(at(20), shift_type=ShiftType.NIGHT)
    Run.objects.create(shift=shift, started_at=at(20, 30), created_by=driver)
    at_place(shift, at(20, 40), lots=3, departed_at=at(20, 50))
    at_place(shift, at(21), lots=5)

    total = find_period_total(date(2026, 10, 15), ShiftType.NIGHT)

    assert (total.run_count, total.cargo_event_count, total.product_lots) == (1, 2, 8)


@pytest.mark.django_db
def test_근무_중인_차는_마지막_정차와_실린_물건(make_shift, vehicle, at_place):
    shift = make_shift(at(20))
    at_place(shift, at(20, 40), lots=3)

    status = find_vehicle_status(vehicle)

    assert status.shift == shift
    assert status.last_stop.place.short_name == "TLB"
    assert status.last_recorded_at == at(20, 40)
    assert len(status.loaded) == 1
    assert status.last_shift is None


@pytest.mark.django_db
def test_근무_없는_차는_마지막_근무(make_shift, vehicle):
    make_shift(at(8, day=14), at(18, day=14))
    last = make_shift(at(8), at(18))

    status = find_vehicle_status(vehicle)

    assert status.shift is None
    assert status.last_shift == last


@pytest.mark.django_db
def test_뷰어는_현황을_본다(viewer, make_shift, vehicle):
    make_shift(at(20))
    Vehicle.objects.create(name="2호")

    response = _client(viewer).get("/api/v1/status/")

    assert response.status_code == 200
    body = response.json()
    assert len(body["vehicles"]) == 2
    driving = next(v for v in body["vehicles"] if v["vehicle"] == str(vehicle.id))
    assert driving["shift"]["driver_name"] == "김기사"


@pytest.mark.django_db
def test_기사는_현황을_못_본다(driver):
    response = _client(driver).get("/api/v1/status/")

    assert response.status_code == 403
