from django.conf import settings
from django.db import models
from django.db.models import F, Q

from core.models import RecordModel
from masters.models import Vehicle


class ShiftType(models.TextChoices):
    """근무 구분."""

    DAY = "day", "주간"
    NIGHT = "night", "야간"


class Shift(RecordModel):
    """근무. 기사 한 명이 차 한 대로 근무 시작부터 종료까지."""

    driver = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        verbose_name="기사",
        on_delete=models.PROTECT,
        related_name="shifts",
    )
    vehicle = models.ForeignKey(
        Vehicle,
        verbose_name="차량",
        on_delete=models.PROTECT,
        related_name="shifts",
    )
    shift_type = models.CharField(
        "근무 구분", max_length=10, choices=ShiftType.choices, db_index=True
    )
    work_date = models.DateField("근무 날짜", db_index=True)
    started_at = models.DateTimeField("시작 시각")
    ended_at = models.DateTimeField("종료 시각", null=True, blank=True)
    start_km = models.PositiveIntegerField("시작 km")
    end_km = models.PositiveIntegerField("종료 km", null=True, blank=True)

    class Meta:
        db_table = "shifts"
        ordering = ["-started_at"]
        verbose_name = "근무"
        verbose_name_plural = "근무"
        constraints = [
            models.CheckConstraint(
                condition=Q(shift_type__in=ShiftType.values),
                name="shifts_type_valid",
            ),
            models.CheckConstraint(
                condition=Q(end_km__isnull=True) | Q(end_km__gte=F("start_km")),
                name="shifts_end_km_gte_start_km",
            ),
            models.CheckConstraint(
                condition=Q(ended_at__isnull=True) | Q(ended_at__gte=F("started_at")),
                name="shifts_ended_after_started",
            ),
            models.UniqueConstraint(
                fields=["vehicle"],
                condition=Q(ended_at__isnull=True, deleted_at__isnull=True),
                name="shifts_one_open_per_vehicle",
            ),
            models.UniqueConstraint(
                fields=["driver"],
                condition=Q(ended_at__isnull=True, deleted_at__isnull=True),
                name="shifts_one_open_per_driver",
            ),
        ]

    def __str__(self):
        return f"{self.work_date} {self.get_shift_type_display()} · {self.driver} · {self.vehicle}"
