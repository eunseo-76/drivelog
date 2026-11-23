"""운행 기록을 만들고 바꾸는 업무 동작. 저장 전에 항상 full_clean() 돌림."""

from datetime import time, timedelta

from django.core.exceptions import ValidationError
from django.db import transaction
from django.utils import timezone

from core.errors import ErrorCode
from core.exceptions import Conflict
from logbook.models import (
    ArriveSource,
    Cargo,
    CargoEvent,
    CargoEventKind,
    DepartSource,
    Run,
    Shift,
    ShiftType,
    Stop,
)
from masters.models import SettingKey
from masters.services import get_setting

CLOCK_SKEW = timedelta(minutes=5)


def shift_type_for(started_at):
    """시작 시간으로 주간/야간을 정한다. 설정값의 두 경계 사이에 시작하면 주간."""
    local = timezone.localtime(started_at).time()
    day_start = time.fromisoformat(get_setting(SettingKey.DAY_SHIFT_START))
    night_start = time.fromisoformat(get_setting(SettingKey.NIGHT_SHIFT_START))
    return ShiftType.DAY if day_start <= local < night_start else ShiftType.NIGHT


def period_of(at):
    """at이 속한 구간 (근무 날짜, 주간/야간). 야간은 시작한 날로 센다(자정 넘으면 전날)."""
    shift_type = shift_type_for(at)
    local = timezone.localtime(at)
    day_start = time.fromisoformat(get_setting(SettingKey.DAY_SHIFT_START))
    work_date = local.date()
    if shift_type == ShiftType.NIGHT and local.time() < day_start:
        work_date -= timedelta(days=1)
    return work_date, shift_type


def previous_period(work_date, shift_type):
    """바로 앞 구간. 야간의 앞은 같은 날 주간, 주간의 앞은 전날 야간."""
    if shift_type == ShiftType.NIGHT:
        return work_date, ShiftType.DAY
    return work_date - timedelta(days=1), ShiftType.NIGHT


@transaction.atomic
def start_shift(*, user, id, vehicle, started_at, start_km):
    """근무를 시작한다. 근무 구분과 근무 날짜는 서버가 정한다."""

    existing = _find_retry(Shift, id, user)

    if existing is not None:
        return existing, False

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
    return shift, True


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


def _check_shift_open(shift):
    """근무가 진행 중인지 확인한다. 끝난 근무에는 기록을 더하지 않는다."""
    if shift.ended_at is not None:
        raise ValidationError("이미 종료된 근무입니다.", code=ErrorCode.SHIFT_ALREADY_ENDED)


def _find_vehicle_id(cargo):
    """물건이 실린 차량의 id. 인수한 정차가 속한 근무의 차량."""
    return (
        CargoEvent.objects.filter(cargo=cargo, kind=CargoEventKind.PICKUP)
        .values_list("stop__shift__vehicle_id", flat=True)
        .first()
    )


def _find_retry(model, id, user):
    """같은 사용자가 같은 id로 다시 보낸 요청이면 기존 기록을 돌려준다.

    처음 보는 id면 None
    다른 사용자가 만든 id면 409
    삭제된 기록도 그대로 돌려준다.
    """
    existing = model.all_objects.filter(pk=id).first()
    if existing is None:
        return None
    if existing.created_by_id != user.id:
        raise Conflict("다른 사용자가 만든 id 입니다.", code=ErrorCode.ID_CONFLICT)
    return existing


def _check_editable(record):
    """고칠 수 있는 기록인지. 근무가 끝나고 record_edit_hours가 지나면 막는다(ADR 0011)."""
    shift = _shift_of(record)
    if shift.ended_at is None:
        return
    hours = int(get_setting(SettingKey.RECORD_EDIT_HOURS))
    if timezone.now() > shift.ended_at + timedelta(hours=hours):
        raise ValidationError(
            f"근무 종료 후 {hours}시간이 지나 고칠 수 없습니다.",
            code=ErrorCode.EDIT_WINDOW_CLOSED,
        )


def _shift_of(record):
    """기록이 속한 근무. 물건은 인수한 정차의 근무."""
    match record:
        case Shift():
            return record
        case Stop() | Run():
            return record.shift
        case CargoEvent():
            return record.stop.shift
        case Cargo():
            pickup = CargoEvent.objects.get(cargo=record, kind=CargoEventKind.PICKUP)
            return pickup.stop.shift
    raise TypeError(f"운행 기록이 아닙니다: {type(record).__name__}")


def _check_version(record, version):
    """앱이 본 version과 서버의 version이 다르면 409. 그 사이에 다른 곳에서 고친 것임."""

    if record.version != version:
        raise Conflict(
            "다른 곳에서 고친 기록 입니다. 다시 불러와 주세요.",
            code=ErrorCode.VERSION_CONFLICT,
        )


def _apply_edit(record, *, version, **changes):
    """기록을 고친다. version 확인 → 값 바꾸기 → version + 1 → 검증 → 저장."""
    _check_editable(record)
    _check_version(record, version)
    for field, value in changes.items():
        setattr(record, field, value)
    record.version += 1
    record.full_clean()
    record.save()
    return record


def _apply_delete(record, *, user, version):
    """기록을 지운다(soft delete). 이력에 남긴다."""
    _check_editable(record)
    _check_version(record, version)
    record.soft_delete(user)


@transaction.atomic
def end_shift(*, shift, ended_at, end_km):
    """근무를 끝낸다. 진행 중인 정차, 회차는 근무 종료 시각으로 함께 닫는다."""

    if shift.ended_at is not None:
        if shift.ended_at == ended_at:
            return shift
        raise ValidationError("이미 종료된 근무입니다.", code=ErrorCode.SHIFT_ALREADY_ENDED)
    _close_open_stop_and_run(shift, ended_at)
    shift.ended_at = ended_at
    shift.end_km = end_km
    shift.version += 1
    shift.full_clean()
    shift.save()
    return shift


@transaction.atomic
def cancel_shift(*, user, shift, version):
    """아무것도 하지 않은 근무를 취소한다. 근무와 그 정차를 함께 지운다(ADR 0010)."""
    _check_shift_open(shift)
    has_records = (
        Run.objects.filter(shift=shift).exists()
        or CargoEvent.objects.filter(stop__shift=shift).exists()
    )
    if has_records:
        raise ValidationError(
            "출발했거나 인수·인계한 근무는 취소할 수 없습니다.",
            code=ErrorCode.SHIFT_HAS_RECORDS,
        )
    _apply_delete(shift, user=user, version=version)
    for stop in Stop.objects.filter(shift=shift):
        stop.soft_delete(user)


@transaction.atomic
def edit_shift(*, shift, version, **changes):
    """근무의 km를 고친다. 시작·종료 시각은 아직 못 고친다(회차 재계산과 함께 나중에)."""
    if "end_km" in changes and shift.ended_at is None:
        raise ValidationError(
            {
                "end_km": ValidationError(
                    "아직 끝나지 않은 근무입니다. 근무 종료로 기록해 주세요.",
                    code=ErrorCode.SHIFT_NOT_ENDED,
                )
            }
        )
    return _apply_edit(shift, version=version, **changes)


@transaction.atomic
def arrive(*, user, id, shift, place, arrive_source, arrived_at):
    """도착을 기록한다. 기지에 도착하면 진행 중인 회차를 닫는다."""

    existing = _find_retry(Stop, id, user)
    if existing is not None:
        return existing, False

    _check_shift_open(shift)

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
    return stop, True


@transaction.atomic
def depart(*, user, stop, departed_at, depart_source):
    """출발을 기록한다. 기지에서 출발하면 새 회차를 시작한다."""

    if stop.departed_at is not None:
        if stop.departed_at == departed_at:
            return stop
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


def _is_base(place):
    """기지인지. 장소를 아직 안 고른 정차(None)는 기지가 아니다."""
    return place is not None and place.is_base


def _sync_run_times(stop, old_arrived_at, old_departed_at):
    """기지 정차의 시각을 고치면, 그 시각에 시작/끝난 회차도 같이 맞춘다."""

    if not _is_base(stop.place):
        return
    if stop.departed_at != old_departed_at:
        run = Run.objects.filter(shift=stop.shift, started_at=old_departed_at).first()
        if run is not None:
            run.started_at = stop.departed_at
            run.version += 1
            run.full_clean()
            run.save()
    if stop.arrived_at != old_arrived_at:
        run = Run.objects.filter(shift=stop.shift, ended_at=old_arrived_at).first()
        if run is not None:
            run.ended_at = stop.arrived_at
            run.version += 1
            run.full_clean()
            run.save()


@transaction.atomic
def edit_stop(*, stop, version, **changes):
    """정차의 장소, 도착/출발 시각을 고친다. 고친 시각은 todo"""
    if "place" in changes and _is_base(changes["place"]) != _is_base(stop.place):
        raise ValidationError(
            {
                "place": ValidationError(
                    "기지와 다른 장소 사이로는 바꿀 수 없습니다.",
                    code=ErrorCode.BASE_CHANGE_NOT_ALLOWED,
                )
            }
        )
    # 기록이 붙은 정차의 장소를 바꾸면 그 기록의 장소도 조용히 바뀐다 (ADR 0009)
    place_changed = "place" in changes and changes["place"] != stop.place
    if place_changed and CargoEvent.objects.filter(stop=stop).exists():
        raise ValidationError(
            {
                "place": ValidationError(
                    "인수·인계 기록이 있는 정차입니다. 그 기록을 먼저 취소해 주세요.",
                    code=ErrorCode.STOP_HAS_CARGO_EVENTS,
                )
            }
        )
    if "departed_at" in changes:
        if stop.departed_at is None:
            raise ValidationError(
                {
                    "departed_at": ValidationError(
                        "아직 출발하지 않은 정차입니다. 출발 버튼으로 기록해 주세요.",
                        code=ErrorCode.STOP_NOT_DEPARTED,
                    )
                }
            )
        changes["depart_source"] = DepartSource.MANUAL

    if "arrived_at" in changes:
        changes["arrive_source"] = ArriveSource.MANUAL

    old_arrived_at, old_departed_at = stop.arrived_at, stop.departed_at
    stop = _apply_edit(stop, version=version, **changes)
    _sync_run_times(stop, old_arrived_at, old_departed_at)

    return stop


@transaction.atomic
def delete_stop(*, user, stop, version):
    """정차를 지운다. 기지 정차나 인수·인계 기록이 있는 정차는 막는다."""

    if _is_base(stop.place):
        raise ValidationError(
            "기지 정차는 지울 수 없습니다.", code=ErrorCode.BASE_CHANGE_NOT_ALLOWED
        )
    if CargoEvent.objects.filter(stop=stop).exists():
        raise ValidationError(
            "인수·인계 기록이 있는 정차입니다. 그 기록을 먼저 지워 주세요.",
            code=ErrorCode.STOP_HAS_CARGO_EVENTS,
        )
    _apply_delete(stop, user=user, version=version)


@transaction.atomic
def pick_up(*, user, id, event_id, stop, recorded_at, **cargo_fields):
    """인수한다. 물건과 인수 기록을 함께 만든다."""

    existing = _find_retry(Cargo, id, user)
    if existing is not None:
        return existing, False

    _check_shift_open(stop.shift)

    cargo = Cargo(id=id, created_by=user, **cargo_fields)
    cargo.full_clean()
    cargo.save(force_insert=True)

    event = CargoEvent(
        id=event_id,
        created_by=user,
        cargo=cargo,
        stop=stop,
        kind=CargoEventKind.PICKUP,
        recorded_at=recorded_at,
    )
    event.full_clean()
    event.save(force_insert=True)
    return cargo, True


@transaction.atomic
def edit_pick_up(*, cargo, version, **changes):
    """인수 때 넣은 물건의 칸을 고친다."""
    return _apply_edit(cargo, version=version, **changes)


@transaction.atomic
def delete_pick_up(*, user, cargo, version):
    """물건을 지운다. 그 물건의 인수, 인계 기록도 함께 지운다(없던 물건)."""
    _apply_delete(cargo, user=user, version=version)
    for event in CargoEvent.objects.filter(cargo=cargo):
        event.soft_delete(user)


@transaction.atomic
def drop_off(*, user, id, cargo, stop, kind, recorded_at, lot_count=None, qty=None):
    """인계한다. 전부 or 일부. 같은 차에 실린 물건만 내릴 수 있다."""

    existing = _find_retry(CargoEvent, id, user)
    if existing is not None:
        return existing, False

    _check_shift_open(stop.shift)
    if _find_vehicle_id(cargo) != stop.shift.vehicle_id:
        raise ValidationError(
            {
                "cargo": ValidationError(
                    "다른 차에 실린 물건입니다.", code=ErrorCode.CARGO_ON_OTHER_VEHICLE
                )
            }
        )
    if CargoEvent.objects.filter(cargo=cargo, kind=CargoEventKind.DROPOFF).exists():
        raise ValidationError(
            {
                "cargo": ValidationError(
                    "이미 전부 인계한 물건입니다.", code=ErrorCode.CARGO_ALREADY_DROPPED
                )
            }
        )
    event = CargoEvent(
        id=id,
        created_by=user,
        cargo=cargo,
        stop=stop,
        kind=kind,
        lot_count=lot_count,
        qty=qty,
        recorded_at=recorded_at,
    )
    event.full_clean()
    event.save(force_insert=True)
    return event, True


@transaction.atomic
def edit_drop_off(*, event, version, **changes):
    """인계 기록의 수량, 시각을 고친다."""

    return _apply_edit(event, version=version, **changes)


@transaction.atomic
def delete_drop_off(*, user, event, version):
    """인계 기록을 지운다. 전부 인계를 지우면 그 물건은 다시 '실린 물건'이 된다."""

    _apply_delete(event, user=user, version=version)
