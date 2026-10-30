import pytest
from django.core.exceptions import ValidationError

from core.errors import ErrorCode
from logbook.tests.conftest import at


@pytest.mark.django_db
def test_끝난_근무와_겹치면_막는다(make_shift):

    make_shift(at(8), at(19))

    shift = make_shift(at(18), at(22), save=False)

    with pytest.raises(ValidationError) as exc_info:
        shift.full_clean()

    assert exc_info.value.error_dict["started_at"][0].code == ErrorCode.SHIFT_OVERLAP
