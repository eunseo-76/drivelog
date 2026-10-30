"""운행 기록 테스트의 공통 준비물."""

from datetime import datetime
from zoneinfo import ZoneInfo

import pytest

from logbook.models import Shift, ShiftType
from masters.models import Vehicle

KST = ZoneInfo("Asia/Seoul")


def at(hour, minute=0, day=15):
    """2026년 10월 day일 hour:minute (한국 시각)."""
    return datetime(2026, 10, day, hour, minute, tzinfo=KST)


@pytest.fixture
def driver(django_user_model):
    return django_user_model.objects.create_user(username="김기사", password="test")


@pytest.fixture
def vehicle():
    return Vehicle.objects.create(name="1호")


@pytest.fixture
def make_shift(driver, vehicle):
    """근무를 DB에 만드는 함수를 돌려준다. 필요한 칸만 바꿔서 쓴다."""

    def _make(started_at, ended_at=None, save=True, **fields):
        values = {
            "driver": driver,
            "vehicle": vehicle,
            "created_by": driver,
            "shift_type": ShiftType.NIGHT,
            "work_date": started_at.date(),
            "started_at": started_at,
            "ended_at": ended_at,
            "start_km": 1000,
            "end_km": 1100 if ended_at else None,
        }
        values.update(fields)
        if not save:
            return Shift(**values)
        return Shift.objects.create(**values)

    return _make
