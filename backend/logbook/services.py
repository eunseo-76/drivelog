"""운행 기록을 만들고 바꾸는 업무 동작. 저장 전에 항상 full_clean() 돌림."""

from datetime import time

from django.core.exceptions import ValidationError
from django.db import transaction
from django.utils import timezone

from core.errors import ErrorCode
from logbook.models import Shift, ShiftType
from masters.models import SettingKey
from masters.services import get_setting


def shift_type_for(started_at):
    """시작 시간으로 주간/야간을 정한다. 설정값의 두 경계 사이에 시작하면 주간."""
    local = timezone.localtime(started_at).time()
    day_start = time.fromisoformat(get_setting(SettingKey.DAY_SHIFT_START))
    night_start = time.fromisoformat(get_setting(SettingKey.NIGHT_SHIFT_START))
    return ShiftType.DAY if day_start <= local < night_start else ShiftType.NIGHT


@transaction.atomic
def start_shift(*, user, id, vehicle, started_at, start_km):
    """근무를 시작한다. 근무 구분과 근무 날짜는 서버가 정한다."""
    if Shift.objects.filter(driver=user, ended_at__isnull=True).exists():
        raise ValidationError("이미 진행 중인 근무가 있습니다.", code=ErrorCode.OPEN_SHIFT_EXISTS)
    shift = Shift(
        id=id,
        driver=user,
        created_by=user,
        vehicle=vehicle,
        started_at=started_at,
        start_km=start_km,
        shift_type=shift_type_for(started_at),
        work_date=timezone.localtime(started_at).date(),
    )
    shift.full_clean()
    shift.save(force_insert=True)
    return shift


@transaction.atomic
def end_shift(*, shift, ended_at, end_km):
    """근무를 끝낸다. 이미 끝난 근무는 막는다. 고치기는 수정 API로"""
    if shift.ended_at is not None:
        raise ValidationError("이미 종료된 근무입니다.", code=ErrorCode.SHIFT_ALREADY_ENDED)
    shift.ended_at = ended_at
    shift.end_km = end_km
    shift.version += 1
    shift.full_clean()
    shift.save()
    return shift
