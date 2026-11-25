import pytest
from rest_framework.test import APIClient

from logbook.models import ArriveSource, DepartSource, Run, Stop
from logbook.tests.conftest import at
from masters.models import Place


@pytest.fixture
def api(driver):
    client = APIClient()
    client.force_authenticate(driver)
    return client


@pytest.fixture
def places():
    return {
        "npt": Place.objects.create(name="뉴프린텍", short_name="NPT", is_base=True),
        "sh": Place.objects.create(name="시화 차고지", short_name="SH", is_base=True),
        "tlb": Place.objects.create(name="티엘비", short_name="TLB"),
    }


def _stop(shift, place, minute, driver):
    run = Run.objects.filter(shift=shift).first() or Run.objects.create(
        shift=shift, started_at=at(8), created_by=driver
    )
    return Stop.objects.create(
        shift=shift,
        run=run,
        place=place,
        arrive_source=ArriveSource.MANUAL,
        arrived_at=at(8, minute),
        # 진행 중인 정차는 근무에 하나뿐이라(DB 제약) 모두 출발한 정차로 만든다.
        departed_at=at(8, minute + 5),
        depart_source=DepartSource.BUTTON,
        created_by=driver,
    )


def _mismatch(api, shift):
    stops = api.get(f"/api/v1/shifts/{shift.id}/logbook/").json()["stops"]
    return [stop["base_mismatch"] for stop in stops]


@pytest.mark.django_db
def test_출발_기지로_돌아오면_기지_다름이_아니다(api, driver, make_shift, places):
    shift = make_shift(at(8))
    for minute, key in [(0, "npt"), (20, "tlb"), (40, "npt")]:
        _stop(shift, places[key], minute, driver)

    assert _mismatch(api, shift) == [False, False, False]


@pytest.mark.django_db
def test_다른_기지에_도착하면_그_정차만_기지_다름(api, driver, make_shift, places):
    shift = make_shift(at(8))
    for minute, key in [(0, "npt"), (20, "tlb"), (40, "sh")]:
        _stop(shift, places[key], minute, driver)

    assert _mismatch(api, shift) == [False, False, True]
