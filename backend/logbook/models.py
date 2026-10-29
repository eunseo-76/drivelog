from django.conf import settings
from django.db import models
from django.db.models import F, Q
from django.utils import timezone

from core.models import RecordModel
from masters.models import Place, Vehicle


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


class Run(RecordModel):
    """회차. 기지에서 출발해 기지로 돌아올 때까지."""

    shift = models.ForeignKey(
        Shift,
        verbose_name="근무",
        on_delete=models.PROTECT,
        related_name="runs",
    )
    started_at = models.DateTimeField("시작 시각")
    ended_at = models.DateTimeField("종료 시각", null=True, blank=True)

    class Meta:
        db_table = "runs"
        ordering = ["started_at"]
        verbose_name = "회차"
        verbose_name_plural = "회차"
        constraints = [
            models.CheckConstraint(
                condition=Q(ended_at__isnull=True) | Q(ended_at__gte=F("started_at")),
                name="runs_ended_after_started",
            ),
            models.UniqueConstraint(
                fields=["shift"],
                condition=Q(ended_at__isnull=True, deleted_at__isnull=True),
                name="runs_one_open_per_shift",
            ),
        ]

    def __str__(self):
        return f"{self.shift} · {timezone.localtime(self.started_at):%H:%M} 출발"


class ArriveSource(models.TextChoices):
    """도착한 거래처를 정한 방법."""

    MANUAL = "manual", "직접 고름"
    SUGGESTED = "suggested", "위치 추천"
    LATER = "later", "나중에 고름"


class Stop(RecordModel):
    """정차. 한 거래처에 도착해서 출발할 때까지."""

    shift = models.ForeignKey(
        Shift,
        verbose_name="근무",
        on_delete=models.PROTECT,
        related_name="stops",
    )
    run = models.ForeignKey(
        Run,
        verbose_name="회차",
        on_delete=models.PROTECT,
        related_name="stops",
        null=True,
        blank=True,
    )
    place = models.ForeignKey(
        Place,
        verbose_name="거래처",
        on_delete=models.PROTECT,
        related_name="stops",
        null=True,
        blank=True,
    )
    arrive_source = models.CharField(
        "거래처 정한 방법", max_length=10, choices=ArriveSource.choices
    )
    arrived_at = models.DateTimeField("도착 시각")
    departed_at = models.DateTimeField("출발 시각", null=True, blank=True)

    class Meta:
        db_table = "stops"
        ordering = ["arrived_at"]
        verbose_name = "정차"
        verbose_name_plural = "정차"
        constraints = [
            models.CheckConstraint(
                condition=Q(arrive_source__in=ArriveSource.values),
                name="stops_arrive_source_valid",
            ),
            models.CheckConstraint(
                condition=Q(arrive_source=ArriveSource.LATER) | Q(place__isnull=False),
                name="stops_place_required_unless_later",
            ),
            models.CheckConstraint(
                condition=Q(departed_at__isnull=True) | Q(departed_at__gte=F("arrived_at")),
                name="stops_departed_after_arrived",
            ),
            models.UniqueConstraint(
                fields=["shift"],
                condition=Q(departed_at__isnull=True, deleted_at__isnull=True),
                name="stops_one_open_per_shift",
            ),
        ]

    def __str__(self):
        place = self.place or "거래처 미정"
        return f"{place} {timezone.localtime(self.arrived_at):%H:%M}"
