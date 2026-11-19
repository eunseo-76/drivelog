import pytest
from django.core.exceptions import ValidationError

from core.errors import ErrorCode
from logbook import services
from logbook.models import ArriveSource, Cargo, CargoEvent, CargoEventKind, Stop
from logbook.tests.conftest import at
from masters.models import Customer, ItemType, Place


@pytest.fixture
def places():
    return (
        Place.objects.create(name="티엘비", short_name="TLB"),
        Place.objects.create(name="아름 일렉트로닉스", short_name="아름"),
    )


@pytest.fixture
def stop(driver, make_shift, places):
    shift = make_shift(at(8))
    return Stop.objects.create(
        shift=shift,
        place=places[0],
        arrive_source=ArriveSource.MANUAL,
        arrived_at=at(9),
        created_by=driver,
    )


def _drop_off_at(stop, driver):
    """정차에 인계 기록 하나를 붙인다."""
    cargo = Cargo.objects.create(
        customer=Customer.objects.create(name="케이프린트", short_name="KP", color="orange"),
        item_type=ItemType.objects.create(name="제판", unit="종"),
        created_by=driver,
    )
    return CargoEvent.objects.create(
        cargo=cargo,
        stop=stop,
        kind=CargoEventKind.DROPOFF,
        recorded_at=at(9, 5),
        created_by=driver,
    )


@pytest.mark.django_db
def test_기록_없는_정차는_장소를_바꾼다(stop, places):
    stop = services.edit_stop(stop=stop, version=stop.version, place=places[1])

    assert stop.place == places[1]


@pytest.mark.django_db
def test_인수_인계_기록이_있으면_장소를_못_바꾼다(stop, places, driver):
    _drop_off_at(stop, driver)

    with pytest.raises(ValidationError) as exc_info:
        services.edit_stop(stop=stop, version=stop.version, place=places[1])

    assert exc_info.value.error_dict["place"][0].code == ErrorCode.STOP_HAS_CARGO_EVENTS


@pytest.mark.django_db
def test_기록을_지우면_다시_장소를_바꾼다(stop, places, driver):
    event = _drop_off_at(stop, driver)
    event.soft_delete(driver)

    stop = services.edit_stop(stop=stop, version=stop.version, place=places[1])

    assert stop.place == places[1]
