from datetime import timedelta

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
    Stop,
)
from logbook.tests.conftest import at
from masters.models import Customer, ItemType, Place, Vehicle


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


@pytest.mark.django_db
def test_달을_주면_그_달_근무만_돌려준다(api, make_shift):
    october = make_shift(at(8), at(18))
    make_shift(at(8, day=3) + timedelta(days=30), at(18, day=3) + timedelta(days=30))

    response = api.get("/api/v1/shifts/?month=2026-10")

    assert response.status_code == 200
    assert [item["id"] for item in response.json()] == [str(october.id)]


@pytest.mark.django_db
def test_근무_목록에_회차_수와_삭제_안_된_인수_인계_수가_있다(api, driver, make_shift):
    shift = make_shift(at(8))
    Run.objects.create(shift=shift, started_at=at(9), ended_at=at(10), created_by=driver)
    Run.objects.create(shift=shift, started_at=at(11), created_by=driver)
    stop = Stop.objects.create(
        shift=shift,
        place=Place.objects.create(name="티엘비", short_name="TLB"),
        arrive_source=ArriveSource.MANUAL,
        arrived_at=at(9, 20),
        created_by=driver,
    )
    customer = Customer.objects.create(name="케이프린트", short_name="KP", color="orange")
    item_type = ItemType.objects.create(name="제판", unit="종")
    events = [
        CargoEvent.objects.create(
            cargo=Cargo.objects.create(customer=customer, item_type=item_type, created_by=driver),
            stop=stop,
            kind=CargoEventKind.PICKUP,
            recorded_at=at(9, 25),
            created_by=driver,
        )
        for _ in range(3)
    ]
    events[0].soft_delete(driver)

    response = api.get("/api/v1/shifts/?month=2026-10")

    item = response.json()[0]
    assert item["run_count"] == 2
    assert item["cargo_event_count"] == 2


@pytest.mark.django_db
def test_가장_최근_근무를_돌려준다(api, make_shift):
    make_shift(at(8), at(18))
    latest = make_shift(at(8, day=16), at(18, day=16))

    response = api.get("/api/v1/shifts/latest/")

    assert response.status_code == 200
    assert response.json()["id"] == str(latest.id)


@pytest.mark.django_db
def test_근무가_없으면_최근_근무는_404(api):
    response = api.get("/api/v1/shifts/latest/")

    assert response.status_code == 404


@pytest.mark.django_db
def test_잘못된_달은_400(api):
    response = api.get("/api/v1/shifts/?month=2026-13")

    assert response.status_code == 400


@pytest.fixture
def owner(django_user_model):
    """모든 기사의 운행 기록 보기 권한과 근무 수정 권한이 있는 대표."""
    user = django_user_model.objects.create_user(username="강대표", password="test")
    group = Group.objects.create(name="admin")
    group.permissions.add(
        *Permission.objects.filter(codename__in=["view_all_logbook", "change_shift"])
    )
    user.groups.add(group)
    return user


@pytest.fixture
def owner_api(owner):
    client = APIClient()
    client.force_authenticate(owner)
    return client


@pytest.mark.django_db
def test_대표는_다른_기사의_운행_기록을_본다(owner_api, make_shift):
    shift = make_shift(at(8))

    response = owner_api.get(f"/api/v1/shifts/{shift.id}/logbook/")

    assert response.status_code == 200
    assert response.json()["shift"]["id"] == str(shift.id)


@pytest.mark.django_db
def test_대표도_다른_기사의_근무는_고칠_수_없다(owner_api, make_shift):
    shift = make_shift(at(8), at(18))

    response = owner_api.patch(
        f"/api/v1/shifts/{shift.id}/", {"end_km": 1200, "version": shift.version}, format="json"
    )

    assert response.status_code == 404


@pytest.mark.django_db
def test_driver를_안_주면_대표도_자기_근무만(owner_api, make_shift):
    make_shift(at(20))

    response = owner_api.get("/api/v1/shifts/?open=true")

    assert response.json() == []


@pytest.mark.django_db
def test_대표는_모든_기사의_근무를_본다(owner_api, owner, make_shift):
    driver_shift = make_shift(at(8), at(18))
    owner_shift = make_shift(at(9), at(19), driver=owner, created_by=owner)

    response = owner_api.get("/api/v1/shifts/?driver=all")

    assert [item["id"] for item in response.json()] == [str(owner_shift.id), str(driver_shift.id)]


@pytest.mark.django_db
def test_대표는_한_기사의_근무만_골라_본다(owner_api, owner, driver, make_shift):
    driver_shift = make_shift(at(8), at(18))
    make_shift(at(9), at(19), driver=owner, created_by=owner)

    response = owner_api.get(f"/api/v1/shifts/?driver={driver.id}")

    assert [item["id"] for item in response.json()] == [str(driver_shift.id)]


@pytest.mark.django_db
def test_권한_없이_모든_기사를_찾으면_403(api):
    response = api.get("/api/v1/shifts/?driver=all")

    assert response.status_code == 403


@pytest.mark.django_db
def test_권한_없이_다른_기사를_찾으면_403(api, owner):
    response = api.get(f"/api/v1/shifts/?driver={owner.id}")

    assert response.status_code == 403


@pytest.mark.django_db
def test_driver가_all도_id도_아니면_400(api):
    response = api.get("/api/v1/shifts/?driver=kim")

    assert response.status_code == 400


@pytest.mark.django_db
def test_차량을_주면_그_차의_근무만(owner_api, make_shift):
    first = make_shift(at(8), at(18))
    other_vehicle = Vehicle.objects.create(name="2호")
    make_shift(at(8, day=16), at(18, day=16), vehicle=other_vehicle)

    response = owner_api.get(f"/api/v1/shifts/?driver=all&vehicle={first.vehicle_id}")

    assert [item["id"] for item in response.json()] == [str(first.id)]


@pytest.mark.django_db
def test_이전_다음_근무(owner_api, make_shift):
    first = make_shift(at(8, day=14), at(18, day=14))
    middle = make_shift(at(8, day=15), at(18, day=15))
    last = make_shift(at(8, day=16), at(18, day=16))

    response = owner_api.get(f"/api/v1/shifts/{middle.id}/adjacent/?driver=all")

    assert response.json() == {"previous": str(first.id), "next": str(last.id)}


@pytest.mark.django_db
def test_처음과_끝_근무의_이전_다음은_null(api, make_shift):
    only = make_shift(at(8), at(18))

    response = api.get(f"/api/v1/shifts/{only.id}/adjacent/")

    assert response.json() == {"previous": None, "next": None}
