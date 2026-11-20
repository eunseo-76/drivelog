from datetime import timedelta

import pytest
from django.core.exceptions import ValidationError
from django.utils import timezone

from core.errors import ErrorCode
from logbook import services
from logbook.models import (
    ArriveSource,
    Cargo,
    CargoEvent,
    CargoEventKind,
    DepartSource,
    Run,
    Shift,
    Stop,
)
from logbook.tests.conftest import at
from masters.models import Customer, ItemType, Place, Setting, SettingKey


@pytest.mark.django_db
def test_끝난_근무와_겹치면_막는다(make_shift):

    make_shift(at(8), at(19))

    shift = make_shift(at(18), at(22), save=False)

    with pytest.raises(ValidationError) as exc_info:
        shift.full_clean()

    assert exc_info.value.error_dict["started_at"][0].code == ErrorCode.SHIFT_OVERLAP


@pytest.mark.django_db
def test_종료_km가_시작_km보다_작으면_막는다(make_shift):
    shift = make_shift(at(8))

    with pytest.raises(ValidationError) as exc_info:
        services.end_shift(shift=shift, ended_at=at(18), end_km=999)

    assert exc_info.value.error_dict["__all__"][0].code == ErrorCode.END_KM_BELOW_START


@pytest.fixture
def started(driver, make_shift):
    """근무 시작 직후: 기지 정차 하나만 있는 근무."""
    shift = make_shift(at(8))
    Stop.objects.create(
        shift=shift,
        place=Place.objects.create(name="뉴프린텍", short_name="NPT", is_base=True),
        arrive_source=ArriveSource.MANUAL,
        arrived_at=at(8),
        created_by=driver,
    )
    return shift


@pytest.mark.django_db
def test_아무것도_안_한_근무는_취소한다(started, driver):
    services.cancel_shift(user=driver, shift=started, version=started.version)

    assert not Shift.objects.filter(pk=started.pk).exists()
    assert not Stop.objects.filter(shift=started).exists()
    assert Stop.all_objects.filter(shift=started).count() == 1


@pytest.mark.django_db
def test_출발한_근무는_취소하지_못한다(started, driver):
    Run.objects.create(shift=started, started_at=at(9), created_by=driver)

    with pytest.raises(ValidationError) as exc_info:
        services.cancel_shift(user=driver, shift=started, version=started.version)

    assert exc_info.value.code == ErrorCode.SHIFT_HAS_RECORDS


@pytest.mark.django_db
def test_인수한_근무는_취소하지_못한다(started, driver):
    CargoEvent.objects.create(
        cargo=Cargo.objects.create(
            customer=Customer.objects.create(name="케이프린트", short_name="KP", color="orange"),
            item_type=ItemType.objects.create(name="제판", unit="종"),
            created_by=driver,
        ),
        stop=Stop.objects.get(shift=started),
        kind=CargoEventKind.PICKUP,
        recorded_at=at(8, 5),
        created_by=driver,
    )

    with pytest.raises(ValidationError) as exc_info:
        services.cancel_shift(user=driver, shift=started, version=started.version)

    assert exc_info.value.code == ErrorCode.SHIFT_HAS_RECORDS


@pytest.mark.django_db
def test_끝난_근무는_취소하지_못한다(driver, make_shift):
    shift = make_shift(at(8), at(18))

    with pytest.raises(ValidationError) as exc_info:
        services.cancel_shift(user=driver, shift=shift, version=shift.version)

    assert exc_info.value.code == ErrorCode.SHIFT_ALREADY_ENDED


def _ended_hours_ago(make_shift, hours):
    """hours시간 전에 끝난 근무."""
    ended_at = timezone.now() - timedelta(hours=hours)
    return make_shift(ended_at - timedelta(hours=8), ended_at)


@pytest.mark.django_db
def test_근무_종료_23시간_뒤에는_고칠_수_있다(make_shift):
    shift = _ended_hours_ago(make_shift, 23)

    shift = services.edit_shift(shift=shift, version=shift.version, end_km=1200)

    assert shift.end_km == 1200


@pytest.mark.django_db
def test_근무_종료_25시간_뒤에는_고칠_수_없다(make_shift):
    shift = _ended_hours_ago(make_shift, 25)

    with pytest.raises(ValidationError) as exc_info:
        services.edit_shift(shift=shift, version=shift.version, end_km=1200)

    assert exc_info.value.code == ErrorCode.EDIT_WINDOW_CLOSED


@pytest.mark.django_db
def test_수정_기한_설정을_늘리면_25시간_뒤에도_고칠_수_있다(make_shift):
    Setting.objects.filter(key=SettingKey.RECORD_EDIT_HOURS).update(value="48")
    shift = _ended_hours_ago(make_shift, 25)

    shift = services.edit_shift(shift=shift, version=shift.version, end_km=1200)

    assert shift.end_km == 1200


@pytest.mark.django_db
def test_기한이_지난_근무의_정차도_지울_수_없다(driver, make_shift):
    shift = _ended_hours_ago(make_shift, 25)
    stop = Stop.objects.create(
        shift=shift,
        place=Place.objects.create(name="티엘비", short_name="TLB"),
        arrive_source=ArriveSource.MANUAL,
        arrived_at=shift.started_at + timedelta(hours=1),
        departed_at=shift.started_at + timedelta(hours=2),
        depart_source=DepartSource.BUTTON,
        created_by=driver,
    )

    with pytest.raises(ValidationError) as exc_info:
        services.delete_stop(user=driver, stop=stop, version=stop.version)

    assert exc_info.value.code == ErrorCode.EDIT_WINDOW_CLOSED
