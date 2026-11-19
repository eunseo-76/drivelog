import pytest
from rest_framework.test import APIClient

from logbook.models import (
    ArriveSource,
    Cargo,
    CargoEvent,
    CargoEventKind,
    DepartSource,
    Run,
    Stop,
)
from logbook.tests.conftest import at
from masters.models import Customer, ItemType, Place


@pytest.fixture
def api(driver):
    client = APIClient()
    client.force_authenticate(driver)
    return client


@pytest.mark.django_db
def test_진행_중인_근무만_돌려준다(api, make_shift):
    make_shift(at(8), at(19))
    open_shift = make_shift(at(20))

    response = api.get("/api/v1/shifts/?open=true")

    assert response.status_code == 200
    assert [item["id"] for item in response.json()] == [str(open_shift.id)]


@pytest.mark.django_db
def test_진행_중인_근무가_없으면_빈_목록(api, make_shift):
    make_shift(at(8), at(19))

    response = api.get("/api/v1/shifts/?open=true")

    assert response.json() == []


@pytest.mark.django_db
def test_근무의_운행_기록을_한_번에_돌려준다(api, driver, make_shift):
    shift = make_shift(at(8))
    base = Place.objects.create(name="뉴프린텍", short_name="NPT", is_base=True)
    Stop.objects.create(
        shift=shift,
        place=base,
        arrive_source=ArriveSource.MANUAL,
        arrived_at=at(8),
        departed_at=at(9),
        depart_source=DepartSource.BUTTON,
        created_by=driver,
    )
    run = Run.objects.create(shift=shift, started_at=at(9), created_by=driver)
    stop = Stop.objects.create(
        shift=shift,
        run=run,
        place=Place.objects.create(name="티엘비", short_name="TLB"),
        arrive_source=ArriveSource.MANUAL,
        arrived_at=at(9, 20),
        created_by=driver,
    )
    CargoEvent.objects.create(
        cargo=Cargo.objects.create(
            customer=Customer.objects.create(name="케이프린트", short_name="KP", color="orange"),
            item_type=ItemType.objects.create(name="제판", unit="종"),
            created_by=driver,
        ),
        stop=stop,
        kind=CargoEventKind.PICKUP,
        recorded_at=at(9, 25),
        created_by=driver,
    )

    response = api.get(f"/api/v1/shifts/{shift.id}/logbook/")

    assert response.status_code == 200
    body = response.json()
    assert body["shift"]["id"] == str(shift.id)
    assert len(body["runs"]) == 1
    assert len(body["stops"]) == 2
    assert len(body["cargos"]) == 1
    assert len(body["cargos"][0]["events"]) == 1


@pytest.mark.django_db
def test_다른_기사의_운행_기록은_404(api, make_shift, django_user_model):
    other = django_user_model.objects.create_user(username="박기사", password="test")
    shift = make_shift(at(8), driver=other, created_by=other)

    response = api.get(f"/api/v1/shifts/{shift.id}/logbook/")

    assert response.status_code == 404
