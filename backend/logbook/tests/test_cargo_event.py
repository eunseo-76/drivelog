import uuid

import pytest
from django.core.exceptions import ValidationError

from core.errors import ErrorCode
from logbook import services
from logbook.models import ArriveSource, Cargo, CargoEvent, CargoEventKind, Stop
from logbook.serializers import CargoSerializer
from logbook.tests.conftest import at
from masters.models import Customer, ItemType, Place


@pytest.fixture
def stop(driver, make_shift):
    return Stop.objects.create(
        shift=make_shift(at(8)),
        place=Place.objects.create(name="티엘비", short_name="TLB"),
        arrive_source=ArriveSource.MANUAL,
        arrived_at=at(9),
        created_by=driver,
    )


@pytest.fixture
def plates(stop, driver):
    """제판 3종을 이 정차에서 인수한 물건."""
    cargo = Cargo.objects.create(
        customer=Customer.objects.create(name="케이프린트", short_name="KP", color="orange"),
        item_type=ItemType.objects.create(name="제판", unit="종"),
        qty=3,
        created_by=driver,
    )
    CargoEvent.objects.create(
        cargo=cargo,
        stop=stop,
        kind=CargoEventKind.PICKUP,
        recorded_at=at(9, 1),
        created_by=driver,
    )
    return cargo


def _drop_part(stop, driver, cargo, qty):
    """수량으로 일부 인계한다."""
    event, _ = services.drop_off(
        user=driver,
        id=uuid.uuid4(),
        cargo=cargo,
        stop=stop,
        kind=CargoEventKind.PARTIAL_DROPOFF,
        recorded_at=at(9, 5),
        qty=qty,
    )
    return event


@pytest.mark.django_db
def test_제품_아닌_물건은_수량으로_일부_인계한다(stop, driver, plates):
    _drop_part(stop, driver, plates, 2)

    data = CargoSerializer(plates).data
    assert data["loaded"] is True
    assert data["remaining_qty"] == 1
    assert data["remaining_lot"] is None


@pytest.mark.django_db
def test_남은_수량보다_많이_내리지_못한다(stop, driver, plates):
    _drop_part(stop, driver, plates, 2)

    with pytest.raises(ValidationError) as exc_info:
        _drop_part(stop, driver, plates, 2)

    assert exc_info.value.error_dict["qty"][0].code == ErrorCode.PARTIAL_EXCEEDS_QTY


@pytest.mark.django_db
def test_수량_없이_일부_인계하지_못한다(stop, driver, plates):
    with pytest.raises(ValidationError) as exc_info:
        _drop_part(stop, driver, plates, None)

    assert exc_info.value.error_dict["qty"][0].code == ErrorCode.QTY_REQUIRED
