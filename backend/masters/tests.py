import pytest
from django.core.exceptions import ValidationError
from rest_framework.test import APIClient

from core.errors import ErrorCode
from masters.models import Customer, CustomerPlace, Place, Setting, SettingKey


def _setting(key, value):
    """마이그레이션이 넣어 둔 설정값 줄의 값을 바꾼다(관리자가 admin에서 고치듯)."""
    setting = Setting.objects.get(key=key)
    setting.value = value
    return setting


@pytest.mark.django_db
@pytest.mark.parametrize("value", ["6시", "25:00", "12:60", "6:00", "06:00:00", ""])
def test_있을_수_없는_시각은_막는다(value):
    setting = _setting(SettingKey.DAY_SHIFT_START, value)

    with pytest.raises(ValidationError) as exc_info:
        setting.full_clean()

    assert exc_info.value.error_dict["value"][0].code == ErrorCode.INVALID_TIME_FORMAT


@pytest.mark.django_db
def test_올바른_시각은_통과한다():
    setting = _setting(SettingKey.DAY_SHIFT_START, "06:00")

    setting.full_clean()


@pytest.mark.django_db
def test_버전이_1_2_3_형식이_아니면_막는다():
    setting = _setting(SettingKey.MIN_APP_VERSION, "1.0")

    with pytest.raises(ValidationError) as exc_info:
        setting.full_clean()

    assert exc_info.value.error_dict["value"][0].code == ErrorCode.INVALID_VERSION_FORMAT


@pytest.mark.django_db
def test_올바른_버전은_통과한다():
    setting = _setting(SettingKey.MIN_APP_VERSION, "1.0.0")

    setting.full_clean()


@pytest.mark.django_db
def test_회차_간격_기준이_숫자가_아니면_막는다():
    setting = _setting(SettingKey.RUN_GAP_NOTICE_MINUTES, "1시간")

    with pytest.raises(ValidationError) as exc_info:
        setting.full_clean()

    assert exc_info.value.error_dict["value"][0].code == ErrorCode.INVALID_NUMBER_FORMAT


@pytest.mark.django_db
def test_카톡_끝맺음은_빈_값도_통과한다():
    setting = _setting(SettingKey.KAKAO_CLOSING, "")

    setting.full_clean()


@pytest.mark.django_db
def test_거래처는_연결_고객사를_기본_여부와_함께_돌려준다(django_user_model):
    customer = Customer.objects.create(name="케이프린트", short_name="KP", color="orange")
    place = Place.objects.create(name="티엘비", short_name="TLB")
    CustomerPlace.objects.create(place=place, customer=customer, is_default=True)
    client = APIClient()
    client.force_authenticate(django_user_model.objects.create_user(username="기사"))

    response = client.get("/api/v1/places/")

    assert response.json()[0]["customer_links"] == [
        {"customer": str(customer.id), "is_default": True}
    ]
