import pytest
from django.core.exceptions import ValidationError

from core.errors import ErrorCode
from logbook import services
from logbook.tests.conftest import at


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
