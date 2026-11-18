import pytest
from django.core.exceptions import ValidationError
from rest_framework.test import APIClient

from core.errors import ErrorCode
from masters.models import Customer, CustomerPlace, Place, Setting, SettingKey


@pytest.mark.django_db
@pytest.mark.parametrize("value", ["6시", "25:00", "12:60", "6:00", "06:00:00", ""])
def test_있을_수_없는_시각은_막는다(value):
    setting = Setting(key=SettingKey.DAY_SHIFT_START, value=value)

    with pytest.raises(ValidationError) as exc_info:
        setting.full_clean()

    assert exc_info.value.error_dict["value"][0].code == ErrorCode.INVALID_TIME_FORMAT


@pytest.mark.django_db
def test_올바른_시각은_통과한다():
    setting = Setting(key=SettingKey.DAY_SHIFT_START, value="06:00")

    setting.full_clean()


@pytest.mark.django_db
def test_버전이_1_2_3_형식이_아니면_막는다():
    setting = Setting(key=SettingKey.MIN_APP_VERSION, value="1.0")

    with pytest.raises(ValidationError) as exc_info:
        setting.full_clean()

    assert exc_info.value.error_dict["value"][0].code == ErrorCode.INVALID_VERSION_FORMAT


@pytest.mark.django_db
def test_올바른_버전은_통과한다():
    setting = Setting(key=SettingKey.MIN_APP_VERSION, value="1.0.0")

    setting.full_clean()


@pytest.mark.django_db
def test_카톡_끝맺음은_빈_값도_통과한다():
    setting = Setting(key=SettingKey.KAKAO_CLOSING, value="")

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
