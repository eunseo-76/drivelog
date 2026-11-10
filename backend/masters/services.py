"""설정값을 꺼내주는 함수 모음"""

from django.core.exceptions import ImproperlyConfigured

from masters.models import Setting, SettingKey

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
