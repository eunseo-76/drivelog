"""운행 기록을 만들고 바꾸는 업무 동작. 저장 전에 항상 full_clean() 돌림."""

from datetime import time, timedelta

from django.core.exceptions import ValidationError
from django.db import transaction
from django.utils import timezone

from core.errors import ErrorCode
from logbook.models import DepartSource, Run, Shift, ShiftType, Stop
from masters.models import SettingKey
from masters.services import get_setting

CLOCK_SKEW = timedelta(minutes=5)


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


def _close_open_stop_and_run(shift, closed_at):
    """출발 안 한 정차와 진행 중인 회차를 주어진 시각으로 닫는다."""
    stop = Stop.objects.filter(shift=shift, departed_at__isnull=True).first()
    if stop is not None:
        stop.departed_at = closed_at
        stop.depart_source = DepartSource.BUTTON
        stop.version += 1
        stop.full_clean()
        stop.save()

    run = Run.objects.filter(shift=shift, ended_at__isnull=True).first()
    if run is not None:
        run.ended_at = closed_at
        run.version += 1
        run.full_clean()
        run.save()


@transaction.atomic
def end_shift(*, shift, ended_at, end_km):
    """근무를 끝낸다. 진행 중인 정차, 회차는 근무 종료 시각으로 함께 닫는다."""
    if shift.ended_at is not None:
        raise ValidationError("이미 종료된 근무입니다.", code=ErrorCode.SHIFT_ALREADY_ENDED)
    _close_open_stop_and_run(shift, ended_at)
    shift.ended_at = ended_at
    shift.end_km = end_km
    shift.version += 1
    shift.full_clean()
    shift.save()
    return shift


@transaction.atomic
def arrive(*, user, id, shift, place, arrive_source, arrived_at):
    """도착을 기록한다. 기지에 도착하면 진행 중인 회차를 닫는다."""
    if shift.ended_at is not None:
        raise ValidationError("이미 종료된 근무입니다.", code=ErrorCode.SHIFT_ALREADY_ENDED)
    if Stop.objects.filter(shift=shift, departed_at__isnull=True).exists():
        raise ValidationError(
            "출발하지 않은 정차가 있습니다. 먼저 출발을 기록해 주세요.",
            code=ErrorCode.OPEN_STOP_EXISTS,
        )
    open_run = Run.objects.filter(shift=shift, ended_at__isnull=True).first()
    at_base = place is not None and place.is_base

    stop = Stop(
        id=id,
        created_by=user,
        shift=shift,
        run=None if at_base else open_run,
        place=place,
        arrive_source=arrive_source,
        arrived_at=arrived_at,
    )
    stop.full_clean()
    stop.save(force_insert=True)

    if at_base and open_run is not None:
        open_run.ended_at = arrived_at
        open_run.version += 1
        open_run.full_clean()
        open_run.save()
    return stop


@transaction.atomic
def depart(*, user, stop, departed_at, depart_source):
    """출발을 기록한다. 기지에서 출발하면 새 회차를 시작한다."""
    if stop.departed_at is not None:
        raise ValidationError("이미 출발한 정차입니다.", code=ErrorCode.STOP_ALREADY_DEPARTED)
    if departed_at > timezone.now() + CLOCK_SKEW:
        raise ValidationError(
            {
                "departed_at": ValidationError(
                    "현재 시각보다 더 늦게 지정할 수 없습니다.", code=ErrorCode.DEPART_IN_FUTURE
                )
            }
        )
    stop.departed_at = departed_at
    stop.depart_source = depart_source
    stop.version += 1
    stop.full_clean()
    stop.save()

    if stop.place is not None and stop.place.is_base:
        run = Run(created_by=user, shift=stop.shift, started_at=departed_at)
        run.full_clean()
        run.save(force_insert=True)
    return stop
