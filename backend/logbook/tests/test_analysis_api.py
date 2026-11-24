from datetime import date

import pytest
from django.contrib.auth.models import Group, Permission
from rest_framework.test import APIClient

from logbook.analysis import (
    AnalysisFilter,
    find_customer_analysis,
    find_customer_detail,
    find_driver_analysis,
    find_driver_detail,
    find_time_breakdown,
    find_vehicle_analysis,
    find_vehicle_detail,
)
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
from masters.models import Customer, ItemType, Place, Process, Vehicle

OCTOBER = AnalysisFilter(start=date(2026, 10, 1), end=date(2026, 10, 31))


def _client(user):
    client = APIClient()
    client.force_authenticate(user)
    return client


@pytest.fixture
def viewer(django_user_model):
    user = django_user_model.objects.create_user(username="박뷰어", password="test")
    group = Group.objects.create(name="viewer")
    group.permissions.add(Permission.objects.get(codename="view_analysis"))
    user.groups.add(group)
    return user


@pytest.fixture
def masters():
    return {
        "kp": Customer.objects.create(name="케이프린트", short_name="KP", color="orange"),
        "ssi": Customer.objects.create(name="SS인더스", short_name="SSI", color="green"),
        "product": ItemType.objects.create(name="제품", unit="PNL", is_product=True),
        "plate": ItemType.objects.create(name="제판", unit="종"),
        "he": Process.objects.create(name="HE"),
        "base": Place.objects.create(name="뉴프린텍", short_name="NPT", is_base=True),
        "tlb": Place.objects.create(name="티엘비", short_name="TLB"),
        "tera": Place.objects.create(name="테라", short_name="테라"),
    }


@pytest.fixture
def record(driver):
    """정차를 만들고 그 자리에서 인수·인계를 남기는 함수들."""

    def stop(shift, place, arrived_at, departed_at):
        return Stop.objects.create(
            shift=shift,
            place=place,
            arrive_source=ArriveSource.MANUAL,
            arrived_at=arrived_at,
            departed_at=departed_at,
            depart_source=DepartSource.BUTTON,
            created_by=driver,
        )

    def pick_up(stop, **fields):
        cargo = Cargo.objects.create(created_by=driver, **fields)
        CargoEvent.objects.create(
            cargo=cargo,
            stop=stop,
            kind=CargoEventKind.PICKUP,
            recorded_at=stop.arrived_at,
            created_by=driver,
        )
        return cargo

    def drop_off(stop, cargo):
        CargoEvent.objects.create(
            cargo=cargo,
            stop=stop,
            kind=CargoEventKind.DROPOFF,
            recorded_at=stop.arrived_at,
            created_by=driver,
        )

    return stop, pick_up, drop_off


@pytest.fixture
def october_shift(make_shift, driver, masters, record):
    """10/15 근무 하나: 회차 1개, KP 제품 2개(HE 5 LOT, 제품 3 LOT) TLB→테라, SSI 제판 1개 TLB→기지."""
    stop, pick_up, drop_off = record
    m = masters
    shift = make_shift(at(8), at(18))
    Run.objects.create(shift=shift, started_at=at(9), ended_at=at(10), created_by=driver)
    tlb = stop(shift, m["tlb"], at(9, 10), at(9, 20))
    he = pick_up(tlb, customer=m["kp"], item_type=m["product"], process=m["he"], lot_count=5)
    plain = pick_up(tlb, customer=m["kp"], item_type=m["product"], lot_count=3)
    plate = pick_up(tlb, customer=m["ssi"], item_type=m["plate"], qty=2)
    tera = stop(shift, m["tera"], at(9, 30), at(9, 40))
    drop_off(tera, he)
    drop_off(tera, plain)
    base = stop(shift, m["base"], at(10), at(10, 5))
    drop_off(base, plate)
    return shift


@pytest.mark.django_db
def test_요약은_회차_근무한_날_인수_인계_제품_LOT(october_shift):
    summary = find_customer_analysis(OCTOBER).summary

    assert (summary.run_count, summary.work_days) == (1, 1)
    assert (summary.cargo_event_count, summary.product_lots) == (6, 8)


@pytest.mark.django_db
def test_고객사별_숫자(october_shift, masters):
    rows = {row.customer.short_name: row for row in find_customer_analysis(OCTOBER).customers}

    kp = rows["KP"]
    assert (kp.cargo_event_count, kp.product_lots, kp.cargo_count) == (4, 8, 2)
    assert kp.top_items == [("HE", 1), ("제품", 1)]
    assert kp.visit_count == 2

    ssi = rows["SSI"]
    assert (ssi.cargo_event_count, ssi.product_lots, ssi.visit_count) == (2, 0, 1)


@pytest.mark.django_db
def test_인수_인계_많은_순(october_shift):
    names = [row.customer.short_name for row in find_customer_analysis(OCTOBER).customers]

    assert names == ["KP", "SSI"]


@pytest.mark.django_db
def test_기간_밖과_다른_차는_빠진다(october_shift):
    november = AnalysisFilter(start=date(2026, 11, 1), end=date(2026, 11, 30))
    other = AnalysisFilter(
        start=OCTOBER.start, end=OCTOBER.end, vehicle=Vehicle.objects.create(name="2호")
    )

    assert find_customer_analysis(november).customers == []
    assert find_customer_analysis(other).summary.run_count == 0


@pytest.mark.django_db
def test_뷰어는_고객사_분석을_본다(viewer, october_shift):
    response = _client(viewer).get("/api/v1/analysis/customers/?start=2026-10-01&end=2026-10-31")

    assert response.status_code == 200
    assert response.json()["customers"][0]["top_items"][0] == {"name": "HE", "count": 1}


@pytest.mark.django_db
def test_기사는_분석을_못_본다(driver):
    response = _client(driver).get("/api/v1/analysis/customers/?start=2026-10-01&end=2026-10-31")

    assert response.status_code == 403


@pytest.mark.django_db
def test_끝이_시작보다_앞이면_400(viewer):
    response = _client(viewer).get("/api/v1/analysis/customers/?start=2026-10-31&end=2026-10-01")

    assert response.status_code == 400
    assert response.json()["errors"][0]["code"] == "invalid_period"


@pytest.fixture
def owner(django_user_model):
    user = django_user_model.objects.create_user(username="이대표", password="test")
    group = Group.objects.create(name="admin")
    group.permissions.add(
        *Permission.objects.filter(codename__in=["view_analysis", "view_driver_detail"])
    )
    user.groups.add(group)
    return user


def _minutes(breakdown):
    return tuple(
        round(seconds / 60)
        for seconds in (breakdown.drive, breakdown.empty, breakdown.stay, breakdown.base_wait)
    )


@pytest.mark.django_db
def test_근무_시간을_주행_공차_체류_기지_대기로_나눈다(october_shift):
    # 8:00 시작 → 9:10 TLB(체류 10) → 9:30 테라(체류 10, KP 인계) → 10:00 기지(대기 5, SSI 인계) → 18:00 종료
    # 첫 정차 전 70분은 기지 대기, 9:20–9:30·9:40–10:00은 실린 물건 있음, 10:05 이후는 공차
    assert _minutes(find_time_breakdown(october_shift)) == (30, 475, 20, 75)


@pytest.mark.django_db
def test_앞_근무에서_넘어온_물건도_실린_것으로_본다(make_shift, masters, record):
    stop, pick_up, _ = record
    m = masters
    first = make_shift(at(8), at(9))
    tlb = stop(first, m["tlb"], at(8, 10), at(8, 20))
    pick_up(tlb, customer=m["ssi"], item_type=m["plate"], qty=1)
    second = make_shift(at(8, day=16), at(9, day=16))
    stop(second, m["tera"], at(8, 30, day=16), at(8, 40, day=16))

    # 8:00–8:30 기지 대기, 테라 체류 10, 8:40–9:00 넘어온 SSI 제판이 실려 있으니 주행
    assert _minutes(find_time_breakdown(second)) == (20, 0, 10, 30)


@pytest.mark.django_db
def test_기사별_숫자_진행_중인_근무는_시간에서_뺀다(october_shift, make_shift, driver):
    open_shift = make_shift(at(19, day=20), shift_type="day")
    Run.objects.create(shift=open_shift, started_at=at(19, 10, day=20), created_by=driver)

    [row] = find_driver_analysis(OCTOBER)

    assert (row.shift_count, row.day_shift_count, row.night_shift_count) == (2, 1, 1)
    assert (row.work_days, row.run_count, row.cargo_event_count) == (2, 2, 6)
    assert row.work_seconds == 10 * 3600


@pytest.mark.django_db
def test_대표는_기사_분석을_본다(owner, october_shift):
    response = _client(owner).get("/api/v1/analysis/drivers/?start=2026-10-01&end=2026-10-31")

    assert response.status_code == 200
    row = response.json()["drivers"][0]
    assert row["driver"]["name"] == "김기사"
    assert (row["work_minutes"], row["drive_minutes"], row["empty_minutes"]) == (600, 30, 475)
    assert (row["stay_minutes"], row["base_wait_minutes"]) == (20, 75)


@pytest.mark.django_db
def test_뷰어는_기사_분석을_못_본다(viewer):
    response = _client(viewer).get("/api/v1/analysis/drivers/?start=2026-10-01&end=2026-10-31")

    assert response.status_code == 403


@pytest.mark.django_db
def test_차량별_계기판_km와_기사별_km(october_shift, make_shift, django_user_model, vehicle):
    other = django_user_model.objects.create_user(username="박기사", password="test")
    make_shift(at(8, day=16), at(18, day=16), driver=other, start_km=1100, end_km=1350)
    make_shift(at(19, day=20))
    second = Vehicle.objects.create(name="2호")
    make_shift(at(8), at(18), vehicle=second, driver=other, start_km=500, end_km=530)

    rows = find_vehicle_analysis(OCTOBER)

    assert [row.vehicle.name for row in rows] == ["1호", "2호"]
    first = rows[0]
    assert (first.km, first.shift_count, first.work_days, first.run_count) == (350, 3, 3, 1)
    assert [(d.driver.username, d.km) for d in first.drivers] == [("박기사", 250), ("김기사", 100)]


@pytest.mark.django_db
def test_뷰어는_차량_분석을_본다(viewer, october_shift):
    response = _client(viewer).get("/api/v1/analysis/vehicles/?start=2026-10-01&end=2026-10-31")

    assert response.status_code == 200
    row = response.json()["vehicles"][0]
    assert (row["vehicle"]["name"], row["km"]) == ("1호", 100)
    assert row["drivers"] == [
        {
            "driver": {"id": str(october_shift.driver_id), "name": "김기사"},
            "km": 100,
            "shift_count": 1,
        }
    ]


@pytest.mark.django_db
def test_고객사_상세_요약(october_shift, masters):
    kp = find_customer_detail(OCTOBER, masters["kp"])
    ssi = find_customer_detail(OCTOBER, masters["ssi"])

    assert (kp.cargo_event_count, kp.product_lots, kp.other_qty) == (4, 8, [])
    assert (ssi.product_lots, ssi.other_qty) == (0, [("제판", "종", 2)])
    # KP는 9:20–9:30만 실려 있었고, SSI 제판은 9:20–9:30과 9:40–10:00 실려 있었다
    assert (kp.loaded_seconds, ssi.loaded_seconds) == (10 * 60, 30 * 60)
    assert ssi.daily == [(date(2026, 10, 15), 2)]


@pytest.mark.django_db
def test_고객사_상세_도착한_곳과_품목(october_shift, masters):
    kp = find_customer_detail(OCTOBER, masters["kp"])

    [tera] = kp.destinations
    assert (tera.place.short_name, tera.count, tera.lots) == ("테라", 2, 8)
    assert [(o.place.short_name, o.count, o.lots) for o in tera.origins] == [("TLB", 2, 8)]
    items = {(i.name, i.cargo_event_count, i.qty, i.unit) for i in kp.items}
    assert items == {("제품 (HE)", 2, 5, "LOT"), ("제품 (기타)", 2, 3, "LOT")}


@pytest.mark.django_db
def test_일부_인계는_내린_곳마다_한_번(make_shift, masters, record, driver):
    stop, pick_up, drop_off = record
    m = masters
    shift = make_shift(at(8), at(18))
    tlb = stop(shift, m["tlb"], at(9), at(9, 10))
    cargo = pick_up(tlb, customer=m["kp"], item_type=m["product"], lot_count=5)
    tera = stop(shift, m["tera"], at(9, 30), at(9, 40))
    CargoEvent.objects.create(
        cargo=cargo,
        stop=tera,
        kind=CargoEventKind.PARTIAL_DROPOFF,
        lot_count=2,
        recorded_at=at(9, 30),
        created_by=driver,
    )
    base = stop(shift, m["base"], at(10), at(10, 5))
    drop_off(base, cargo)

    rows = find_customer_detail(OCTOBER, m["kp"]).destinations

    assert sorted((d.place.short_name, d.count, d.lots) for d in rows) == [
        ("NPT", 1, 3),
        ("테라", 1, 2),
    ]


@pytest.mark.django_db
def test_뷰어는_고객사_상세를_본다(viewer, october_shift, masters):
    url = f"/api/v1/analysis/customers/{masters['ssi'].pk}/?start=2026-10-01&end=2026-10-31"
    response = _client(viewer).get(url)

    assert response.status_code == 200
    body = response.json()
    assert (body["cargo_event_count"], body["loaded_minutes"]) == (2, 30)
    assert body["destinations"][0]["place"]["short_name"] == "NPT"
    assert body["daily"] == [{"date": "2026-10-15", "cargo_event_count": 2}]


@pytest.mark.django_db
def test_기사_상세_근무_목록과_물건_넘김(october_shift, make_shift, masters, record, driver):
    stop, pick_up, _ = record
    left = make_shift(at(8, day=16), at(18, day=16), start_km=1100, end_km=1130)
    tlb = stop(left, masters["tlb"], at(9, day=16), at(9, 10, day=16))
    pick_up(tlb, customer=masters["kp"], item_type=masters["plate"], qty=1)
    make_shift(at(19, day=20), shift_type="day", start_km=1130)

    detail = find_driver_detail(OCTOBER, driver)

    assert (detail.shift_count, detail.work_days, detail.km) == (3, 3, 130)
    assert (detail.run_count, detail.cargo_event_count) == (1, 7)
    assert [(line.shift.work_date.day, line.km, line.handed_over) for line in detail.shifts] == [
        (20, None, False),
        (16, 30, True),
        (15, 100, False),
    ]
    assert detail.daily[date(2026, 10, 15)].run_count == 1


@pytest.mark.django_db
def test_대표는_기사_상세를_보고_뷰어는_못_본다(owner, viewer, october_shift, driver):
    url = f"/api/v1/analysis/drivers/{driver.pk}/?start=2026-10-01&end=2026-10-31"

    response = _client(owner).get(url)
    assert _client(viewer).get(url).status_code == 403

    assert response.status_code == 200
    body = response.json()
    assert (body["work_minutes"], body["km"], body["drive_minutes"]) == (600, 100, 30)
    [line] = body["shifts"]
    assert (line["vehicle"]["name"], line["run_count"], line["handed_over"]) == ("1호", 1, False)
    assert len(line["runs"]) == 1
    assert body["daily"] == [
        {"date": "2026-10-15", "run_count": 1, "cargo_event_count": 6, "km": 100}
    ]


@pytest.mark.django_db
def test_차량_상세_기사별_근무와_운행기록부(october_shift, make_shift, django_user_model, vehicle):
    other = django_user_model.objects.create_user(username="박기사", password="test")
    make_shift(at(8, day=16), at(18, day=16), driver=other, start_km=1100, end_km=1350)
    make_shift(at(19, day=20), start_km=1350)

    detail = find_vehicle_detail(OCTOBER, vehicle)

    assert (detail.km, detail.shift_count, detail.work_days, detail.run_count) == (350, 3, 3, 1)
    assert [(d.driver.username, d.shift_count, d.km) for d in detail.drivers] == [
        ("박기사", 1, 250),
        ("김기사", 2, 100),
    ]
    assert detail.work_seconds == 20 * 3600
    assert [s.work_date.day for s in detail.shifts] == [20, 16, 15]
    assert detail.daily_km[date(2026, 10, 16)] == 250


@pytest.mark.django_db
def test_뷰어는_차량_상세를_본다(viewer, october_shift, vehicle):
    url = f"/api/v1/analysis/vehicles/{vehicle.pk}/?start=2026-10-01&end=2026-10-31"
    response = _client(viewer).get(url)

    assert response.status_code == 200
    body = response.json()
    assert (body["km"], body["work_minutes"], body["drive_minutes"]) == (100, 600, 30)
    [line] = body["logbook"]
    assert (line["start_km"], line["end_km"], line["km"]) == (1000, 1100, 100)
    assert line["driver"]["name"] == "김기사"
    assert body["daily"] == [{"date": "2026-10-15", "km": 100}]
