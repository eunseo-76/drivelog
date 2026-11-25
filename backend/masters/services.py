"""기준 정보 쓰기(추가·수정)와 설정값을 꺼내주는 함수 모음"""

from django.core.exceptions import ImproperlyConfigured, ValidationError
from django.db import transaction
from django.db.models import Max

from core.errors import ErrorCode
from masters.models import CustomerPlace, Place, Setting, SettingKey

DEFAULTS = {
    SettingKey.DAY_SHIFT_START: "05:00",
    SettingKey.NIGHT_SHIFT_START: "17:00",
    SettingKey.KAKAO_CLOSING: "",
    SettingKey.MIN_APP_VERSION: "1.0.0",
}


def get_setting(key):
    """설정값을 읽는다. 줄이 없으면 기본 값을 돌려준다."""
    value = Setting.objects.filter(key=key).values_list("value", flat=True).first()
    if value is None:
        raise ImproperlyConfigured(f"설정값 '{key.label}'이(가) 없습니다. admin에서 넣어 주세요.")
    return value


def create_master(model, **fields):
    """기준 정보 한 줄을 만든다. 차량·고객사처럼 따로 규칙이 없는 것."""
    return _save(model(**fields))


def edit_master(obj, **changes):
    """기준 정보의 고칠 칸만 바꾼다. 사용 중지도 active=False로 여기서."""
    for name, value in changes.items():
        setattr(obj, name, value)
    return _save(obj)


def create_sorted(model, **fields):
    """품목·공정을 만든다. 순서는 맨 뒤(순서 바꾸기는 /admin에서)."""
    last = model.objects.aggregate(last=Max("sort_order"))["last"]
    return _save(model(sort_order=(last or 0) + 1, **fields))


def edit_vehicle(vehicle, **changes):
    """차량을 고친다. 근무 중인 차량은 사용 중지할 수 없다."""
    turning_off = changes.get("active") is False and vehicle.active
    if turning_off and vehicle.shifts.filter(ended_at__isnull=True).exists():
        raise ValidationError(
            {
                "active": ValidationError(
                    "근무 중인 차량은 사용 중지할 수 없습니다.", code=ErrorCode.VEHICLE_IN_USE
                )
            }
        )
    return edit_master(vehicle, **changes)


@transaction.atomic
def create_place(*, customer_links=(), **fields):
    """거래처를 만들고 연결 고객사를 붙인다."""
    place = _save(Place(**fields))
    _replace_links(place, customer_links)
    return place


@transaction.atomic
def edit_place(place, *, customer_links=None, **changes):
    """거래처를 고친다. customer_links가 오면 연결 고객사를 통째로 바꾼다.
    정차 기록이 있는 거래처는 기지 여부를 바꿀 수 없다(지난 회차가 틀어지므로)."""
    changing_base = "is_base" in changes and changes["is_base"] != place.is_base
    if changing_base and place.stops.exists():
        raise ValidationError(
            {
                "is_base": ValidationError(
                    "정차 기록이 있는 거래처는 기지 여부를 바꿀 수 없습니다.",
                    code=ErrorCode.BASE_CHANGE_NOT_ALLOWED,
                )
            }
        )
    edit_master(place, **changes)
    if customer_links is not None:
        _replace_links(place, customer_links)
    return place


def _replace_links(place, links):
    """연결 고객사를 links(고객사, 기본 여부 목록)로 맞춘다. 있으면 기본은 꼭 하나."""
    _check_links(links)
    wanted = {link["customer"].pk: link["is_default"] for link in links}
    for old in place.customer_links.all():
        if old.customer_id not in wanted:
            old.delete()
        elif old.is_default:
            # 기본은 한 곳만 허용(DB 제약)이라 먼저 내려 두고 아래에서 다시 정한다.
            old.is_default = False
            old.save()
    for customer_id, is_default in wanted.items():
        link, _ = CustomerPlace.objects.get_or_create(place=place, customer_id=customer_id)
        if link.is_default != is_default:
            link.is_default = is_default
            link.save()


def _check_links(links):
    """같은 고객사가 두 번 오거나, 연결이 있는데 기본이 하나가 아니면 막는다."""
    customers = [link["customer"].pk for link in links]
    if len(customers) != len(set(customers)):
        raise ValidationError(
            {
                "customer_links": ValidationError(
                    "같은 고객사가 두 번 있습니다.", code=ErrorCode.DUPLICATE_CUSTOMER
                )
            }
        )
    defaults = sum(1 for link in links if link["is_default"])
    if links and defaults != 1:
        raise ValidationError(
            {
                "customer_links": ValidationError(
                    "연결 고객사 중 기본을 하나 골라 주세요.", code=ErrorCode.ONE_DEFAULT_CUSTOMER
                )
            }
        )


def _save(obj):
    """저장 전에 모델 검증(full_clean)을 거친다."""
    obj.full_clean()
    obj.save()
    return obj
