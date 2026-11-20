import re

from django.core.exceptions import ValidationError
from django.db import models
from django.db.models import F, Q
from simple_history.models import HistoricalRecords

from core.errors import ErrorCode
from core.models import BaseModel


class Vehicle(BaseModel):
    """차량. 근무를 시작할 때 기사가 고른다."""

    name = models.CharField("이름", max_length=50, unique=True)
    model_name = models.CharField("차종", max_length=100, blank=True)
    plate_no = models.CharField("차량 번호", max_length=20, blank=True)
    active = models.BooleanField("사용 중", default=True)
    history = HistoricalRecords()

    class Meta:
        db_table = "vehicles"
        verbose_name = "차량"
        verbose_name_plural = "차량"
        ordering = ["name"]

    def __str__(self):
        return self.name


class CustomerColor(models.TextChoices):
    """고객사 칩 색"""

    RED = "red", "빨강"
    ORANGE = "orange", "주황"
    GREEN = "green", "초록"
    PURPLE = "purple", "보라"
    BLUE = "blue", "파랑"
    GRAY = "gray", "회색"


class Customer(BaseModel):
    """고객사. 운송비를 내는 회사. 화면에서는 색 칩으로 구분한다."""

    name = models.CharField("이름", max_length=50, unique=True)
    short_name = models.CharField("약칭", max_length=10, unique=True)
    color = models.CharField("칩 색", max_length=10, choices=CustomerColor.choices)
    active = models.BooleanField("사용 중", default=True)
    history = HistoricalRecords()

    class Meta:
        db_table = "customers"
        verbose_name = "고객사"
        verbose_name_plural = "고객사"
        ordering = ["name"]
        constraints = [
            models.CheckConstraint(
                condition=Q(color__in=CustomerColor.values),
                name="customers_color_valid",
            ),
        ]

    def __str__(self):
        return f"{self.short_name} {self.name}"


class Place(BaseModel):
    """거래처. 차가 들르는 모든 장소. 기지도 거래처의 하나다."""

    name = models.CharField("이름", max_length=50, unique=True)
    short_name = models.CharField("약칭", max_length=20, unique=True)
    address = models.CharField("주소", max_length=200, blank=True)
    latitude = models.DecimalField("위도", max_digits=9, decimal_places=6, null=True, blank=True)
    longitude = models.DecimalField("경도", max_digits=9, decimal_places=6, null=True, blank=True)
    radius_m = models.PositiveIntegerField("도착 인식 반경(m)", default=100)
    is_base = models.BooleanField("기지", default=False)
    building = models.CharField("같은 건물", max_length=50, blank=True)
    active = models.BooleanField("사용 중", default=True)
    customers = models.ManyToManyField(
        Customer,
        verbose_name="연결 고객사",
        through="CustomerPlace",
        related_name="places",
        blank=True,
    )
    history = HistoricalRecords()

    class Meta:
        db_table = "places"
        verbose_name = "거래처"
        verbose_name_plural = "거래처"
        ordering = ["name"]

    def __str__(self):
        return self.name


class CustomerPlace(BaseModel):
    """거래처와 고객사의 연결. 이 거래처에서 인수할 때 고를 수 있는 고객사."""

    place = models.ForeignKey(
        Place,
        verbose_name="거래처",
        on_delete=models.PROTECT,
        related_name="customer_links",
    )
    customer = models.ForeignKey(
        Customer,
        verbose_name="고객사",
        on_delete=models.PROTECT,
        related_name="place_links",
    )
    is_default = models.BooleanField("기본", default=False)
    history = HistoricalRecords()

    class Meta:
        db_table = "customer_places"
        verbose_name = "연결 고객사"
        verbose_name_plural = "연결 고객사"
        constraints = [
            models.UniqueConstraint(
                fields=["place", "customer"],
                name="customer_places_place_customer_unique",
            ),
            models.UniqueConstraint(
                fields=["place"],
                condition=Q(is_default=True),
                name="customer_places_one_default_per_place",
            ),
        ]

    def __str__(self):
        return f"{self.place.short_name} – {self.customer.short_name}"


class ItemType(BaseModel):
    """품목. 인수할 때 고르는 물건 종류와 그 수량 단위."""

    name = models.CharField("이름", max_length=20, unique=True)
    unit = models.CharField("단위", max_length=10)
    is_product = models.BooleanField(
        "제품 여부",
        default=False,
        help_text="켜면 LOT 수 필수, 공정·대차 입력이 나타난다.",
    )
    sort_order = models.PositiveSmallIntegerField("표시 순서", default=0)
    active = models.BooleanField("사용 중", default=True)
    history = HistoricalRecords()

    class Meta:
        db_table = "item_types"
        ordering = ["sort_order", "name"]
        verbose_name = "품목"
        verbose_name_plural = "품목"

    def __str__(self):
        return self.name


class Process(BaseModel):
    """공정. 제품이 거친 공정."""

    name = models.CharField("이름", max_length=20, unique=True)
    sort_order = models.PositiveSmallIntegerField("표시 순서", default=0)
    active = models.BooleanField("사용 중", default=True)
    history = HistoricalRecords()

    class Meta:
        db_table = "processes"
        ordering = ["sort_order", "name"]
        verbose_name = "공정"
        verbose_name_plural = "공정"

    def __str__(self):
        return self.name


class RouteStandard(BaseModel):
    """거리 표. 거래처 A에서 B로 갈 때의 표준 거리와 시간. 방향마다 한 줄."""

    from_place = models.ForeignKey(
        Place,
        verbose_name="출발 거래처",
        on_delete=models.PROTECT,
        related_name="routes_from",
    )
    to_place = models.ForeignKey(
        Place,
        verbose_name="도착 거래처",
        on_delete=models.PROTECT,
        related_name="routes_to",
    )
    std_meters = models.PositiveIntegerField("표준 거리(m)")
    std_minutes = models.PositiveSmallIntegerField("표준 시간(분)")
    memo = models.CharField("메모", max_length=200, blank=True)
    history = HistoricalRecords()

    class Meta:
        db_table = "route_standards"
        ordering = ["from_place__name", "to_place__name"]
        verbose_name = "거리 표"
        verbose_name_plural = "거리 표"
        constraints = [
            models.UniqueConstraint(
                fields=["from_place", "to_place"],
                name="route_standards_from_to_unique",
            ),
            models.CheckConstraint(
                condition=~Q(from_place=F("to_place")),
                name="route_standards_from_ne_to",
            ),
        ]

    def __str__(self):
        return f"{self.from_place.short_name} → {self.to_place.short_name}"


class SettingKey(models.TextChoices):
    """설정값 항목 목록."""

    DAY_SHIFT_START = "day_shift_start", "주간 시작 시각"
    NIGHT_SHIFT_START = "night_shift_start", "야간 시작 시각"
    KAKAO_CLOSING = "kakao_closing", "카톡 끝맺음 문구"
    MIN_APP_VERSION = "min_app_version", "앱 최소 버전"
    RUN_GAP_NOTICE_MINUTES = "run_gap_notice_minutes", "회차 간격 표시 기준(분)"
    RECORD_EDIT_HOURS = "record_edit_hours", "기록 수정 기한(근무 종료 후 시간)"


TIME_KEYS = {SettingKey.DAY_SHIFT_START, SettingKey.NIGHT_SHIFT_START}
TIME_PATTERN = re.compile(r"([01]\d|2[0-3]):[0-5]\d")
VERSION_PATTERN = re.compile(r"\d+\.\d+\.\d+")
NUMBER_KEYS = {SettingKey.RUN_GAP_NOTICE_MINUTES, SettingKey.RECORD_EDIT_HOURS}
NUMBER_PATTERN = re.compile(r"\d+")


class Setting(BaseModel):
    """설정값. 관리자 화면에서 바꾸는 값. 키 하나에 한 줄."""

    key = models.CharField("항목", max_length=50, choices=SettingKey.choices, unique=True)
    value = models.TextField("값", blank=True)
    description = models.CharField("설명", max_length=200, blank=True)
    history = HistoricalRecords()

    class Meta:
        db_table = "settings"
        ordering = ["key"]
        verbose_name = "설정값"
        verbose_name_plural = "설정값"
        constraints = [
            models.CheckConstraint(
                condition=Q(key__in=SettingKey.values),
                name="settings_key_valid",
            ),
        ]

    def __str__(self):
        return self.get_key_display()

    def clean(self):
        super().clean()
        if self.key in TIME_KEYS and not TIME_PATTERN.fullmatch(self.value):
            raise ValidationError(
                {
                    "value": ValidationError(
                        "시각은 HH:MM 형식으로 넣어 주세요. 예: 06:00",
                        code=ErrorCode.INVALID_TIME_FORMAT,
                    )
                }
            )
        if self.key == SettingKey.MIN_APP_VERSION and not VERSION_PATTERN.fullmatch(self.value):
            raise ValidationError(
                {
                    "value": ValidationError(
                        "버전은 1.2.3 형식으로 넣어 주세요.",
                        code=ErrorCode.INVALID_VERSION_FORMAT,
                    )
                }
            )
        if self.key in NUMBER_KEYS and not NUMBER_PATTERN.fullmatch(self.value):
            raise ValidationError(
                {
                    "value": ValidationError(
                        "숫자로만 넣어 주세요. 예: 60",
                        code=ErrorCode.INVALID_NUMBER_FORMAT,
                    )
                }
            )
