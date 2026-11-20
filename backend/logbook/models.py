from django.conf import settings
from django.core.exceptions import ValidationError
from django.db import models
from django.db.models import F, Q, Sum
from django.utils import timezone

from core.errors import ErrorCode
from core.models import RecordModel
from masters.models import Customer, ItemType, Place, Process, Vehicle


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
        permissions = [
            ("view_status", "현황 보기"),
            ("view_analysis", "분석 보기"),
            ("view_driver_detail", "기사 상세 보기"),
            ("export_excel", "엑셀 내보내기"),
            ("view_history", "수정 이력 보기"),
            ("view_all_logbook", "모든 기사의 운행 기록 보기"),
        ]
        constraints = [
            models.CheckConstraint(
                condition=Q(shift_type__in=ShiftType.values),
                name="shifts_type_valid",
            ),
            models.CheckConstraint(
                condition=Q(end_km__isnull=True) | Q(end_km__gte=F("start_km")),
                name="shifts_end_km_gte_start_km",
                violation_error_code=ErrorCode.END_KM_BELOW_START,
                violation_error_message="종료 km가 시작 km보다 작습니다.",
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

    def clean(self):
        super().clean()
        if self.vehicle_id is None or self.started_at is None:
            return
        others = Shift.objects.filter(vehicle_id=self.vehicle_id).exclude(pk=self.pk)
        others = others.filter(Q(ended_at__isnull=True) | Q(ended_at__gt=self.started_at))
        if self.ended_at is not None:
            others = others.filter(started_at__lt=self.ended_at)
        if others.exists():
            raise ValidationError(
                {
                    "started_at": ValidationError(
                        "이 차량은 같은 시간에 다른 근무가 있습니다.",
                        code=ErrorCode.SHIFT_OVERLAP,
                    )
                }
            )


def _outside_shift(shift, start, end):
    """start~end가 근무 시간을 벗어나면 True. 진행 중인 근무는 끝이 없는 것으로 본다."""
    if start < shift.started_at:
        return True
    if shift.ended_at is None:
        return False
    return start > shift.ended_at or (end is not None and end > shift.ended_at)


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

    def clean(self):
        super().clean()
        if self.shift_id is None or self.started_at is None:
            return
        if _outside_shift(self.shift, self.started_at, self.ended_at):
            raise ValidationError(
                {
                    "started_at": ValidationError(
                        "회차 시각이 근무 시간을 벗어났습니다.",
                        code=ErrorCode.OUTSIDE_SHIFT_TIME,
                    )
                }
            )


class ArriveSource(models.TextChoices):
    """도착한 거래처를 정한 방법."""

    MANUAL = "manual", "직접 고름"
    SUGGESTED = "suggested", "위치 추천"
    LATER = "later", "나중에 고름"


class DepartSource(models.TextChoices):
    """출발 시간을 기록한 방법."""

    BUTTON = "button", "버튼"
    MANUAL = "manual", "나중에 입력"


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
    depart_source = models.CharField(
        "출발 기록 방법", max_length=10, choices=DepartSource.choices, blank=True
    )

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
            models.CheckConstraint(
                condition=Q(departed_at__isnull=True, depart_source="")
                | Q(departed_at__isnull=False, depart_source__in=DepartSource.values),
                name="stops_depart_source_matches_departed",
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

    def clean(self):
        super().clean()
        if self.shift_id is None or self.arrived_at is None:
            return
        if self.run_id is not None and self.run.shift_id != self.shift_id:
            raise ValidationError(
                {
                    "run": ValidationError(
                        "이 회차는 다른 근무의 회차입니다.",
                        code=ErrorCode.SHIFT_MISMATCH,
                    )
                }
            )
        if _outside_shift(self.shift, self.arrived_at, self.departed_at):
            raise ValidationError(
                {
                    "arrived_at": ValidationError(
                        "정차 시각이 근무 시간을 벗어났습니다.",
                        code=ErrorCode.OUTSIDE_SHIFT_TIME,
                    )
                }
            )


class Cargo(RecordModel):
    """물건. 한 번 인수해서 인계할 때까지 함께 다니는 짐 한 묶음."""

    customer = models.ForeignKey(
        Customer,
        verbose_name="고객사",
        on_delete=models.PROTECT,
        related_name="cargos",
    )
    requester = models.ForeignKey(
        Place,
        verbose_name="의뢰처",
        on_delete=models.PROTECT,
        related_name="requested_cargos",
        null=True,
        blank=True,
    )
    item_type = models.ForeignKey(
        ItemType,
        verbose_name="품목",
        on_delete=models.PROTECT,
        related_name="cargos",
    )
    process = models.ForeignKey(
        Process,
        verbose_name="공정",
        on_delete=models.PROTECT,
        related_name="cargos",
        null=True,
        blank=True,
    )
    lot_count = models.PositiveIntegerField("LOT 수", null=True, blank=True)
    qty = models.PositiveIntegerField("수량", null=True, blank=True)
    carts = models.PositiveSmallIntegerField("대차 수", null=True, blank=True)
    destination = models.ForeignKey(
        Place,
        verbose_name="목적지",
        on_delete=models.PROTECT,
        related_name="destination_cargos",
        null=True,
        blank=True,
    )
    used_suggestion = models.BooleanField("추천값 그대로 씀", default=False)
    memo = models.CharField("메모", max_length=200, blank=True)

    class Meta:
        db_table = "cargos"
        ordering = ["created_at"]
        verbose_name = "물건"
        verbose_name_plural = "물건"
        constraints = [
            models.CheckConstraint(
                condition=Q(lot_count__isnull=True) | Q(lot_count__gte=1),
                name="cargos_lot_count_gte_1",
            ),
            models.CheckConstraint(
                condition=Q(qty__isnull=True) | Q(qty__gte=1),
                name="cargos_qty_gte_1",
            ),
            models.CheckConstraint(
                condition=Q(carts__isnull=True) | Q(carts__gte=1),
                name="cargos_carts_gte_1",
            ),
        ]

    def __str__(self):
        return f"{self.customer.short_name} {self.item_type}"

    def clean(self):
        super().clean()
        errors = {}
        if self.item_type_id is not None:
            self._check_product_fields(errors)
        self._check_active_places(errors)
        self._check_lot_covers_dropped(errors)
        if errors:
            raise ValidationError(errors)

    def _check_product_fields(self, errors):
        """제품이면 LOT 수가 있어야 하고, 제품이 아니면 제품 전용 칸이 비어 있어야 한다."""
        if self.item_type.is_product:
            if self.lot_count is None:
                errors["lot_count"] = ValidationError(
                    "제품은 LOT 수를 넣어야 합니다.", code=ErrorCode.LOT_COUNT_REQUIRED
                )
            return
        product_only = {
            "process": self.process_id,
            "lot_count": self.lot_count,
            "carts": self.carts,
        }
        for field, value in product_only.items():
            if value is not None:
                errors[field] = ValidationError(
                    "제품일 때만 넣을 수 있습니다.", code=ErrorCode.PRODUCT_ONLY_FIELD
                )

    def _check_active_places(self, errors):
        """새로 고른 의뢰처·목적지는 사용 중인 거래처여야 한다."""
        before = (
            Cargo.all_objects.filter(pk=self.pk).values("requester_id", "destination_id").first()
            or {}
        )
        for field in ("requester", "destination"):
            place_id = getattr(self, f"{field}_id")
            if place_id is None or place_id == before.get(f"{field}_id"):
                continue
            if not Place.objects.filter(pk=place_id, active=True).exists():
                errors[field] = ValidationError(
                    "사용 중지된 거래처입니다.", code=ErrorCode.INACTIVE_PLACE
                )

    def _check_lot_covers_dropped(self, errors):
        """LOT 수를 줄여도, 이미 일부 인계한 합보다 작아지면 안 된다."""

        if self._state.adding or self.lot_count is None:
            return
        done = (
            CargoEvent.objects.filter(
                cargo_id=self.pk, kind=CargoEventKind.PARTIAL_DROPOFF
            ).aggregate(total=Sum("lot_count"))["total"]
            or 0
        )
        if self.lot_count < done:
            errors["lot_count"] = ValidationError(
                f"이미 {done} LOT을 일부 인계했습니다.",
                code=ErrorCode.PARTIAL_EXCEEDS_LOT,
            )


class CargoEventKind(models.TextChoices):
    """인수·인계 종류."""

    PICKUP = "pickup", "인수"
    DROPOFF = "dropoff", "인계"
    PARTIAL_DROPOFF = "partial_dropoff", "일부 인계"


class CargoEvent(RecordModel):
    """인수·인계. 어느 정차에서 어느 물건을 싣거나 내렸나. 1번이 1건."""

    cargo = models.ForeignKey(
        Cargo,
        verbose_name="물건",
        on_delete=models.PROTECT,
        related_name="events",
    )
    stop = models.ForeignKey(
        Stop,
        verbose_name="정차",
        on_delete=models.PROTECT,
        related_name="cargo_events",
    )
    kind = models.CharField("종류", max_length=20, choices=CargoEventKind.choices)
    lot_count = models.PositiveIntegerField("LOT 수", null=True, blank=True)
    qty = models.PositiveIntegerField("수량", null=True, blank=True)
    recorded_at = models.DateTimeField("기록 시각")

    class Meta:
        db_table = "cargo_events"
        ordering = ["recorded_at"]
        verbose_name = "인수·인계"
        verbose_name_plural = "인수·인계"
        constraints = [
            models.CheckConstraint(
                condition=Q(kind__in=CargoEventKind.values),
                name="cargo_events_kind_valid",
            ),
            models.CheckConstraint(
                condition=Q(kind=CargoEventKind.PARTIAL_DROPOFF)
                | Q(lot_count__isnull=True, qty__isnull=True),
                name="cargo_events_amount_only_for_partial",
            ),
            models.CheckConstraint(
                condition=~Q(kind=CargoEventKind.PARTIAL_DROPOFF)
                | Q(lot_count__isnull=False)
                | Q(qty__isnull=False),
                name="cargo_events_partial_has_amount",
            ),
            models.CheckConstraint(
                condition=Q(lot_count__isnull=True) | Q(lot_count__gte=1),
                name="cargo_events_lot_count_gte_1",
            ),
            models.CheckConstraint(
                condition=Q(qty__isnull=True) | Q(qty__gte=1),
                name="cargo_events_qty_gte_1",
            ),
            models.UniqueConstraint(
                fields=["cargo"],
                condition=Q(kind=CargoEventKind.PICKUP, deleted_at__isnull=True),
                name="cargo_events_one_pickup_per_cargo",
            ),
            models.UniqueConstraint(
                fields=["cargo"],
                condition=Q(kind=CargoEventKind.DROPOFF, deleted_at__isnull=True),
                name="cargo_events_one_dropoff_per_cargo",
            ),
        ]

    def __str__(self):
        return f"{self.get_kind_display()} · {self.cargo}"

    def clean(self):
        super().clean()
        if self.cargo_id is None or self.stop_id is None or self.recorded_at is None:
            return
        errors = {}
        self._check_stop_time(errors)
        self._check_order(errors)
        if self.kind == CargoEventKind.PARTIAL_DROPOFF:
            if self.cargo.item_type.is_product:
                self._check_partial_lot(errors)
            else:
                self._check_partial_qty(errors)
        if errors:
            raise ValidationError(errors)

    def _check_stop_time(self, errors):
        """기록 시각은 그 정차의 도착부터 출발 사이여야 한다."""
        stop = self.stop
        too_early = self.recorded_at < stop.arrived_at
        too_late = stop.departed_at is not None and self.recorded_at > stop.departed_at
        if too_early or too_late:
            errors["recorded_at"] = ValidationError(
                "기록 시각이 정차 시간을 벗어났습니다.", code=ErrorCode.OUTSIDE_STOP_TIME
            )

    def _check_order(self, errors):
        """인계는 인수보다 뒤여야 한다. 인수를 고칠 때는 이미 있는 인계보다 앞이어야 한다."""
        if "recorded_at" in errors:
            return
        others = CargoEvent.objects.filter(cargo_id=self.cargo_id).exclude(pk=self.pk)
        if self.kind == CargoEventKind.PICKUP:
            broken = others.filter(recorded_at__lt=self.recorded_at).exists()
        else:
            broken = not others.filter(
                kind=CargoEventKind.PICKUP, recorded_at__lte=self.recorded_at
            ).exists()
        if broken:
            errors["recorded_at"] = ValidationError(
                "인계는 인수보다 뒤에 기록해야 합니다.", code=ErrorCode.DROPOFF_BEFORE_PICKUP
            )

    def _partial_total(self, field):
        """이 물건의 다른 일부 인계 기록에서 field의 합."""
        return (
            CargoEvent.objects.filter(cargo_id=self.cargo_id, kind=CargoEventKind.PARTIAL_DROPOFF)
            .exclude(pk=self.pk)
            .aggregate(total=Sum(field))["total"]
            or 0
        )

    def _check_partial_qty(self, errors):
        """제품이 아닌 물건의 일부 인계는 수량으로 센다. 그 합이 물건의 수량을 넘으면 안 된다."""
        cargo = self.cargo
        if self.lot_count is not None:
            errors["lot_count"] = ValidationError(
                "LOT 수는 제품에만 넣습니다.", code=ErrorCode.PRODUCT_ONLY_FIELD
            )
        if self.qty is None:
            errors["qty"] = ValidationError(
                "일부 인계는 수량을 넣어야 합니다.", code=ErrorCode.QTY_REQUIRED
            )
            return
        if cargo.qty is None:
            errors["qty"] = ValidationError(
                "수량 없이 인수한 물건은 일부 인계할 수 없습니다.",
                code=ErrorCode.PARTIAL_EXCEEDS_QTY,
            )
            return
        done = self._partial_total("qty")
        if done + self.qty > cargo.qty:
            errors["qty"] = ValidationError(
                f"남은 수량은 {cargo.qty - done}입니다.", code=ErrorCode.PARTIAL_EXCEEDS_QTY
            )

    def _check_partial_lot(self, errors):
        """제품의 일부 인계는 LOT 수가 있어야 하고, 그 합이 물건의 LOT 수를 넘으면 안 된다."""
        cargo = self.cargo
        if self.lot_count is None:
            errors["lot_count"] = ValidationError(
                "제품의 일부 인계는 LOT 수를 넣어야 합니다.",
                code=ErrorCode.LOT_COUNT_REQUIRED,
            )
            return
        if cargo.lot_count is None:
            return
        done = self._partial_total("lot_count")
        if done + self.lot_count > cargo.lot_count:
            errors["lot_count"] = ValidationError(
                f"남은 LOT은 {cargo.lot_count - done}개입니다.",
                code=ErrorCode.PARTIAL_EXCEEDS_LOT,
            )
