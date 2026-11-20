"""설정값 '기록 수정 기한(근무 종료 후 시간)'의 시작값 24를 넣는다(ADR 0011).

이미 있는 줄은 건드리지 않으므로 admin에서 바꾼 값은 그대로 남는다.
"""

from django.db import migrations


def add_setting(apps, schema_editor):
    """record_edit_hours 줄이 없으면 24로 넣는다."""
    Setting = apps.get_model("masters", "Setting")
    Setting.objects.get_or_create(key="record_edit_hours", defaults={"value": "24"})


class Migration(migrations.Migration):
    dependencies = [
        ("masters", "0008_remove_setting_settings_key_valid_and_more"),
    ]

    operations = [
        migrations.RunPython(add_setting, migrations.RunPython.noop),
    ]
