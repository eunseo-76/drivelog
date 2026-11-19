"""설정값 줄을 넣는다: 새로 생긴 회차 간격 표시 기준, 그리고 0005에서 빠진 시작값.

0005_initial_settings는 함수만 있고 operations가 비어 있어 실제로 실행되지 않았다.
이미 있는 줄은 건드리지 않으므로 admin에서 바꾼 값은 그대로 남는다.
"""

from django.db import migrations

INITIAL_SETTINGS = {
    "day_shift_start": "05:00",
    "night_shift_start": "17:00",
    "kakao_closing": "",
    "min_app_version": "1.0.0",
    "run_gap_notice_minutes": "60",
}


def add_settings(apps, schema_editor):
    """없는 설정값 줄만 시작값으로 넣는다."""
    Setting = apps.get_model("masters", "Setting")
    for key, value in INITIAL_SETTINGS.items():
        Setting.objects.get_or_create(key=key, defaults={"value": value})


class Migration(migrations.Migration):
    dependencies = [
        ("masters", "0006_remove_setting_settings_key_valid_and_more"),
    ]

    operations = [
        migrations.RunPython(add_settings, migrations.RunPython.noop),
    ]
