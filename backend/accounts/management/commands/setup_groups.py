"""그룹과 권한을 권한 표대로 맞추는 관리 명령어."""

from django.contrib.auth.models import Group, Permission
from django.core.management.base import BaseCommand, CommandError
from django.db import transaction

MASTER_MODELS = [
    "vehicle",
    "customer",
    "place",
    "customerplace",
    "itemtype",
    "process",
    "routestandard",
]
LOGBOOK_MODELS = ["shift", "run", "stop", "cargo", "cargoevent"]
ADMIN_MENUS = [
    "view_status",
    "view_analysis",
    "view_driver_detail",
    "export_excel",
    "view_history",
    "view_all_logbook",
]
VIEWER_MENUS = ["view_status", "view_analysis"]


def perms(app_label, models, actions):
    """'앱.동작_모델' 형식의 권한 이름 목록을 만든다."""
    return [f"{app_label}.{action}_{model}" for model in models for action in actions]


GROUP_PERMISSIONS = {
    "admin": [
        *perms("masters", MASTER_MODELS, ["view", "add", "change"]),
        *perms("masters", ["setting"], ["view", "change"]),
        *perms("accounts", ["user"], ["view", "add", "change"]),
        *perms("logbook", LOGBOOK_MODELS, ["view", "add", "change"]),
        *[f"logbook.{name}" for name in ADMIN_MENUS],
    ],
    "driver": [
        *perms("masters", MASTER_MODELS, ["view"]),
        *perms("logbook", LOGBOOK_MODELS, ["view", "add", "change"]),
    ],
    "viewer": [
        *perms("masters", MASTER_MODELS, ["view"]),
        *[f"logbook.{name}" for name in VIEWER_MENUS],
    ],
}


class Command(BaseCommand):
    help = "그룹(admin, driver, viewer)을 만들고 권한을 권한 표대로 맞춘다."

    @transaction.atomic
    def handle(self, *args, **options):
        for group_name, names in GROUP_PERMISSIONS.items():
            permissions = [self.get_permission(name) for name in names]
            group, created = Group.objects.get_or_create(name=group_name)
            group.permissions.set(permissions)
            status = "만듦" if created else "맞춤"
            self.stdout.write(f"{group_name}: {status}, 권한 {len(permissions)}개")
        self.stdout.write(self.style.SUCCESS("완료"))

    def get_permission(self, name):
        """'앱.코드명'으로 권한을 찾는다. 없으면 멈춘다."""
        app_label, codename = name.split(".")
        try:
            return Permission.objects.get(content_type__app_label=app_label, codename=codename)
        except Permission.DoesNotExist:
            raise CommandError(
                f"권한 {name}이(가) 없습니다. migrate를 먼저 했는지, 모델 이름이 맞는지 확인하세요."
            ) from None
