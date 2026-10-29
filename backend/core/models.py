import uuid

from django.conf import settings
from django.db import models
from django.utils import timezone
from simple_history.models import HistoricalRecords


class BaseModel(models.Model):
    """모든 모델의 공통 부모. id(UUID), 만든 시각, 고친 시각."""

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    created_at = models.DateTimeField("만든 시각", auto_now_add=True)
    updated_at = models.DateTimeField("고친 시각", auto_now=True)

    class Meta:
        abstract = True


class AliveManager(models.Manager):
    """지우지 않은 기록만 돌려주는 매니저."""

    def get_queryset(self):
        return super().get_queryset().filter(deleted_at__isnull=True)


class RecordModel(BaseModel):
    """운행 기록 공통 부모. 만든 사람, 소프트 삭제, version, 변경 이력."""

    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        verbose_name="만든 사람",
        on_delete=models.PROTECT,
        related_name="+",
    )
    deleted_at = models.DateTimeField("지운 시각", null=True, blank=True)
    deleted_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        verbose_name="지운 사람",
        on_delete=models.PROTECT,
        null=True,
        blank=True,
        related_name="+",
    )
    version = models.PositiveIntegerField("버전", default=1)

    objects = AliveManager()
    all_objects = models.Manager()  # noqa: DJ012 - objects가 먼저 와야 기본 매니저 됨
    history = HistoricalRecords(inherit=True)

    class Meta:
        abstract = True

    def soft_delete(self, user):
        self.deleted_at = timezone.now()
        self.deleted_by = user
        self.version += 1
        self.save(update_fields=["deleted_at", "deleted_by", "version", "updated_at"])
