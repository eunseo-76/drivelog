"""개발용: 운행 기록과 그 이력을 모두 지운다. DEBUG일 때만 동작한다."""

from django.conf import settings
from django.core.management.base import BaseCommand, CommandError
from django.db import transaction

from logbook.models import Cargo, CargoEvent, Run, Shift, Stop

MODELS_IN_DELETE_ORDER = [CargoEvent, Cargo, Stop, Run, Shift]


class Command(BaseCommand):
    help = "개발용: 근무·회차·정차·물건·인수·인계와 그 이력을 모두 지운다."

    @transaction.atomic
    def handle(self, *args, **options):
        if not settings.DEBUG:
            raise CommandError("DEBUG가 꺼진 서버에서는 실행할 수 없습니다.")
        for model in MODELS_IN_DELETE_ORDER:
            count, _ = model.all_objects.all().delete()
            model.history.all().delete()
            self.stdout.write(f"{model._meta.verbose_name}: {count}개 지움")
        self.stdout.write(self.style.SUCCESS("완료"))
