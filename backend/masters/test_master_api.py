import pytest
from django.contrib.auth.models import Group, Permission
from rest_framework.test import APIClient

from core.errors import ErrorCode
from logbook.models import ArriveSource, Shift, ShiftType, Stop
from logbook.tests.conftest import at
from masters.models import Customer, ItemType, Place, Process, Vehicle

MASTER_MODELS = ["vehicle", "customer", "place", "customerplace", "itemtype", "process"]


def _client(user):
    client = APIClient()
    client.force_authenticate(user)
    return client


@pytest.fixture
def admin(django_user_model):
    """기준 정보 add·change 권한이 있는 관리자"""
    user = django_user_model.objects.create_user(username="대표", password="test")
    group = Group.objects.create(name="admin")
    codenames = [f"{action}_{model}" for model in MASTER_MODELS for action in ("add", "change")]
    group.permissions.add(*Permission.objects.filter(codename__in=codenames))
    user.groups.add(group)
    return _client(user)


@pytest.fixture
def driver(django_user_model):
    user = django_user_model.objects.create_user(username="김기사", password="test")
    return _client(user)


def _codes(response):
    return [error["code"] for error in response.json()["errors"]]


@pytest.mark.django_db
def test_관리자는_차량을_추가하고_고친다(admin):
    created = admin.post("/api/v1/vehicles/", {"name": "4호", "model_name": "1톤 탑차"})
    assert created.status_code == 201
    assert created.json()["in_use"] is False

    vehicle_id = created.json()["id"]
    edited = admin.patch(f"/api/v1/vehicles/{vehicle_id}/", {"plate_no": "경기 80바 1234"})
    assert edited.status_code == 200
    assert edited.json()["model_name"] == "1톤 탑차"
    assert edited.json()["plate_no"] == "경기 80바 1234"


@pytest.mark.django_db
def test_기사는_기준_정보를_추가할_수_없다(driver):
    response = driver.post("/api/v1/vehicles/", {"name": "4호"})

    assert response.status_code == 403


@pytest.mark.django_db
def test_기사도_목록은_본다(driver):
    Vehicle.objects.create(name="1호")

    assert driver.get("/api/v1/vehicles/").status_code == 200


@pytest.mark.django_db
def test_지우기는_없다(admin):
    vehicle = Vehicle.objects.create(name="1호")

    response = admin.delete(f"/api/v1/vehicles/{vehicle.pk}/")

    # 권한 검사(delete 권한 없음)가 먼저라 405가 아니라 403이 나온다.
    assert response.status_code == 403
    assert Vehicle.objects.filter(pk=vehicle.pk).exists()


@pytest.mark.django_db
def test_이름이_겹치면_막는다(admin):
    Customer.objects.create(name="케이프린트", short_name="KP", color="orange")

    response = admin.post(
        "/api/v1/customers/", {"name": "케이프린트", "short_name": "KP2", "color": "red"}
    )

    assert response.status_code == 400
    assert "unique" in _codes(response)


@pytest.mark.django_db
def test_자기_이름은_그대로_두고_다른_칸만_고칠_수_있다(admin):
    customer = Customer.objects.create(name="케이프린트", short_name="KP", color="orange")

    response = admin.patch(
        f"/api/v1/customers/{customer.pk}/", {"name": "케이프린트", "color": "blue"}
    )

    assert response.status_code == 200
    assert response.json()["color"] == "blue"


@pytest.mark.django_db
def test_근무_중인_차량은_사용_중지할_수_없다(admin, django_user_model):
    vehicle = Vehicle.objects.create(name="1호")
    someone = django_user_model.objects.create_user(username="박기사", password="test")
    Shift.objects.create(
        driver=someone,
        vehicle=vehicle,
        created_by=someone,
        shift_type=ShiftType.DAY,
        work_date=at(8).date(),
        started_at=at(8),
        start_km=1000,
    )

    response = admin.patch(f"/api/v1/vehicles/{vehicle.pk}/", {"active": False})

    assert response.status_code == 400
    assert _codes(response) == [ErrorCode.VEHICLE_IN_USE]


@pytest.mark.django_db
def test_품목과_공정은_맨_뒤에_붙는다(admin):
    ItemType.objects.create(name="제품", unit="PNL", sort_order=3)
    Process.objects.create(name="베이킹", sort_order=5)

    item = admin.post("/api/v1/item-types/", {"name": "지그", "unit": "개"})
    process = admin.post("/api/v1/processes/", {"name": "HP"})

    assert item.json()["sort_order"] == 4
    assert process.json()["sort_order"] == 6


@pytest.fixture
def customers():
    return [
        Customer.objects.create(name="뉴프린텍", short_name="NPT", color="purple"),
        Customer.objects.create(name="SS인더스", short_name="SSI", color="green"),
    ]


@pytest.mark.django_db
def test_거래처를_연결_고객사와_함께_추가한다(admin, customers):
    npt, ssi = customers
    response = admin.post(
        "/api/v1/places/",
        {
            "name": "티엘비",
            "short_name": "TLB",
            "customer_links": [
                {"customer": str(npt.pk), "is_default": True},
                {"customer": str(ssi.pk)},
            ],
        },
        format="json",
    )

    assert response.status_code == 201
    links = {link["customer"]: link["is_default"] for link in response.json()["customer_links"]}
    assert links == {str(npt.pk): True, str(ssi.pk): False}


@pytest.mark.django_db
def test_연결_고객사를_바꾸면_기본도_옮겨진다(admin, customers):
    npt, ssi = customers
    place = Place.objects.create(name="티엘비", short_name="TLB")
    place.customer_links.create(customer=npt, is_default=True)

    response = admin.patch(
        f"/api/v1/places/{place.pk}/",
        {"customer_links": [{"customer": str(ssi.pk), "is_default": True}]},
        format="json",
    )

    assert response.status_code == 200
    assert response.json()["customer_links"] == [{"customer": str(ssi.pk), "is_default": True}]


@pytest.mark.django_db
@pytest.mark.parametrize("defaults", [(False, False), (True, True)])
def test_연결_고객사가_있으면_기본은_꼭_하나(admin, customers, defaults):
    links = [
        {"customer": str(customer.pk), "is_default": is_default}
        for customer, is_default in zip(customers, defaults, strict=True)
    ]

    response = admin.post(
        "/api/v1/places/",
        {"name": "티엘비", "short_name": "TLB", "customer_links": links},
        format="json",
    )

    assert response.status_code == 400
    assert _codes(response) == [ErrorCode.ONE_DEFAULT_CUSTOMER]


@pytest.mark.django_db
def test_거래처의_좌표와_반경은_앱에서_못_바꾼다(admin):
    place = Place.objects.create(name="티엘비", short_name="TLB")

    admin.patch(f"/api/v1/places/{place.pk}/", {"radius_m": 5}, format="json")

    place.refresh_from_db()
    assert place.radius_m == 100


@pytest.mark.django_db
def test_정차_기록이_없으면_기지로_바꿀_수_있다(admin):
    place = Place.objects.create(name="시화 차고지", short_name="SH")

    response = admin.patch(f"/api/v1/places/{place.pk}/", {"is_base": True}, format="json")

    assert response.status_code == 200
    assert response.json()["is_base"] is True


@pytest.mark.django_db
def test_정차_기록이_있으면_기지_여부를_못_바꾼다(admin, django_user_model):
    place = Place.objects.create(name="티엘비", short_name="TLB")
    someone = django_user_model.objects.create_user(username="박기사", password="test")
    vehicle = Vehicle.objects.create(name="1호")
    shift = Shift.objects.create(
        driver=someone,
        vehicle=vehicle,
        created_by=someone,
        shift_type=ShiftType.DAY,
        work_date=at(8).date(),
        started_at=at(8),
        start_km=1000,
    )
    Stop.objects.create(
        shift=shift,
        place=place,
        arrive_source=ArriveSource.MANUAL,
        arrived_at=at(9),
        created_by=someone,
    )

    response = admin.patch(f"/api/v1/places/{place.pk}/", {"is_base": True}, format="json")

    assert response.status_code == 400
    assert _codes(response) == [ErrorCode.BASE_CHANGE_NOT_ALLOWED]
