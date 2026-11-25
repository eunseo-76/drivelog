"""운행 기록 API의 JSON 포맷"""

from rest_framework import serializers

from accounts.serializers import UserSummarySerializer, display_name
from core.errors import ErrorCode
from logbook.queries import ALL_DRIVERS
from masters.models import Customer, ItemType, Place, Process, Vehicle

from .models import (
    ArriveSource,
    Cargo,
    CargoEvent,
    CargoEventKind,
    DepartSource,
    Run,
    Shift,
    Stop,
)


class ShiftSerializer(serializers.ModelSerializer):
    """근무. 응답용."""

    class Meta:
        model = Shift
        fields = [
            "id",
            "driver",
            "vehicle",
            "shift_type",
            "work_date",
            "started_at",
            "ended_at",
            "start_km",
            "end_km",
            "version",
        ]


class ShiftListQuery(serializers.Serializer):
    """근무 목록 조건. month는 2026-11 형식, driver는 기사 id 또는 all."""

    open = serializers.BooleanField(required=False)
    month = serializers.DateField(required=False, input_formats=["%Y-%m"])
    driver = serializers.CharField(required=False)
    vehicle = serializers.UUIDField(required=False)

    def validate_driver(self, value):
        if value == ALL_DRIVERS:
            return value
        return serializers.UUIDField().to_internal_value(value)


class ShiftListSerializer(ShiftSerializer):
    """근무 목록 한 줄. 회차 수, 인수·인계 수를 더한다."""

    run_count = serializers.IntegerField(read_only=True)
    cargo_event_count = serializers.IntegerField(read_only=True)

    class Meta(ShiftSerializer.Meta):
        fields = [*ShiftSerializer.Meta.fields, "run_count", "cargo_event_count"]


class ShiftStartInput(serializers.Serializer):
    """근무 시작 요청."""

    id = serializers.UUIDField()
    vehicle = serializers.PrimaryKeyRelatedField(queryset=Vehicle.objects.filter(active=True))
    started_at = serializers.DateTimeField()
    start_km = serializers.IntegerField(min_value=0)


class ShiftEndInput(serializers.Serializer):
    """근무 종료 요청."""

    ended_at = serializers.DateTimeField()
    end_km = serializers.IntegerField(min_value=0)


class ShiftEditInput(serializers.Serializer):
    """근무 수정. km만 고친다."""

    version = serializers.IntegerField()
    start_km = serializers.IntegerField(required=False)
    end_km = serializers.IntegerField(required=False)


class OwnShiftField(serializers.PrimaryKeyRelatedField):
    """로그인 한 기사의 근무만 고를 수 있는 필드."""

    def get_queryset(self):
        return Shift.objects.filter(driver=self.context["request"].user)


class OwnStopField(serializers.PrimaryKeyRelatedField):
    """로그인 한 기사의 근무에 속한 정차만 고를 수 있는 필드."""

    def get_queryset(self):
        return Stop.objects.filter(shift__driver=self.context["request"].user)


class StopSerializer(serializers.ModelSerializer):
    """정차. 응답용. base_mismatch는 근무 운행 기록(logbook)에서만 계산하고, 나머지는 False."""

    base_mismatch = serializers.SerializerMethodField()

    class Meta:
        model = Stop
        fields = [
            "id",
            "shift",
            "run",
            "place",
            "arrive_source",
            "arrived_at",
            "departed_at",
            "depart_source",
            "version",
            "base_mismatch",
        ]

    def get_base_mismatch(self, stop):
        return getattr(stop, "base_mismatch", False)


class RunSerializer(serializers.ModelSerializer):
    """회차. 응답용."""

    class Meta:
        model = Run
        fields = ["id", "shift", "started_at", "ended_at", "version"]


class StopArriveInput(serializers.Serializer):
    """도착 요청."""

    id = serializers.UUIDField()
    shift = OwnShiftField()
    place = serializers.PrimaryKeyRelatedField(
        queryset=Place.objects.filter(active=True), allow_null=True
    )
    arrive_source = serializers.ChoiceField(choices=ArriveSource.choices)
    arrived_at = serializers.DateTimeField()


class StopDepartInput(serializers.Serializer):
    """출발 요청."""

    departed_at = serializers.DateTimeField()
    depart_source = serializers.ChoiceField(
        choices=DepartSource.choices, default=DepartSource.BUTTON
    )


class StopEditInput(serializers.Serializer):
    """정차 수정. 고칠 칸만 보낸다. 근무는 못 바꾼다."""

    version = serializers.IntegerField()
    place = serializers.PrimaryKeyRelatedField(queryset=Place.objects.all(), required=False)
    arrived_at = serializers.DateTimeField(required=False)
    departed_at = serializers.DateTimeField(required=False)


class CargoEventSerializer(serializers.ModelSerializer):
    """인수, 인계 기록. 응답용."""

    class Meta:
        model = CargoEvent
        fields = ["id", "kind", "stop", "lot_count", "qty", "recorded_at", "version"]


class CargoSerializer(serializers.ModelSerializer):
    """물건. 실려 있는지, 남은 LOT, 인수 정보, 기록 목록을 함께 돌려준다."""

    events = CargoEventSerializer(many=True, read_only=True)
    loaded = serializers.SerializerMethodField()
    remaining_lot = serializers.SerializerMethodField()
    remaining_qty = serializers.SerializerMethodField()
    picked_up_at = serializers.SerializerMethodField()
    picked_up_place = serializers.SerializerMethodField()

    class Meta:
        model = Cargo
        fields = [
            "id",
            "customer",
            "requester",
            "item_type",
            "process",
            "lot_count",
            "qty",
            "carts",
            "destination",
            "used_suggestion",
            "memo",
            "version",
            "loaded",
            "remaining_lot",
            "remaining_qty",
            "picked_up_at",
            "picked_up_place",
            "events",
        ]

    def _pickup(self, cargo):
        return next((e for e in cargo.events.all() if e.kind == CargoEventKind.PICKUP), None)

    def get_loaded(self, cargo):
        return not any(e.kind == CargoEventKind.DROPOFF for e in cargo.events.all())

    def get_remaining_lot(self, cargo):
        if cargo.lot_count is None:
            return None
        if not self.get_loaded(cargo):
            return 0
        partial = sum(
            e.lot_count or 0 for e in cargo.events.all() if e.kind == CargoEventKind.PARTIAL_DROPOFF
        )
        return cargo.lot_count - partial

    def get_remaining_qty(self, cargo):
        """제품이 아닌 물건의 남은 수량. 제품(LOT이 있는 물건)은 LOT으로 세므로 None."""
        if cargo.lot_count is not None or cargo.qty is None:
            return None
        if not self.get_loaded(cargo):
            return 0
        partial = sum(
            e.qty or 0 for e in cargo.events.all() if e.kind == CargoEventKind.PARTIAL_DROPOFF
        )
        return cargo.qty - partial

    def get_picked_up_at(self, cargo):
        pickup = self._pickup(cargo)
        if pickup is None:
            return None
        return serializers.DateTimeField().to_representation(pickup.recorded_at)

    def get_picked_up_place(self, cargo):
        pickup = self._pickup(cargo)
        return pickup.stop.place_id if pickup else None


class CargoPickUpInput(serializers.Serializer):
    """인수 요청. 물건과 인수 기록을 함께 받는다."""

    id = serializers.UUIDField()
    event_id = serializers.UUIDField()
    stop = OwnStopField()
    recorded_at = serializers.DateTimeField()
    customer = serializers.PrimaryKeyRelatedField(queryset=Customer.objects.filter(active=True))
    requester = serializers.PrimaryKeyRelatedField(
        queryset=Place.objects.all(), allow_null=True, required=False
    )
    item_type = serializers.PrimaryKeyRelatedField(queryset=ItemType.objects.filter(active=True))
    process = serializers.PrimaryKeyRelatedField(
        queryset=Process.objects.filter(active=True), allow_null=True, required=False
    )
    lot_count = serializers.IntegerField(min_value=1, allow_null=True, required=False)
    qty = serializers.IntegerField(min_value=1, allow_null=True, required=False)
    carts = serializers.IntegerField(min_value=1, allow_null=True, required=False)
    destination = serializers.PrimaryKeyRelatedField(
        queryset=Place.objects.all(), allow_null=True, required=False
    )
    used_suggestion = serializers.BooleanField(default=False)
    memo = serializers.CharField(max_length=200, allow_blank=True, required=False)


class CargoPickUpEditInput(serializers.Serializer):
    """인수 수정. 고칠 물건 칸만 보낸다. 인수 시각·정차는 못 바꾼다."""

    version = serializers.IntegerField()
    customer = serializers.PrimaryKeyRelatedField(queryset=Customer.objects.all(), required=False)
    requester = serializers.PrimaryKeyRelatedField(queryset=Place.objects.all(), required=False)
    item_type = serializers.PrimaryKeyRelatedField(queryset=ItemType.objects.all(), required=False)
    lot_count = serializers.IntegerField(required=False, allow_null=True)
    qty = serializers.IntegerField(required=False, allow_null=True)
    carts = serializers.IntegerField(required=False, allow_null=True)
    destination = serializers.PrimaryKeyRelatedField(queryset=Place.objects.all(), required=False)


class CargoDropOffInput(serializers.Serializer):
    """인계 요청. 전부 또는 일부."""

    id = serializers.UUIDField()
    cargo = serializers.PrimaryKeyRelatedField(queryset=Cargo.objects.all())
    stop = OwnStopField()
    kind = serializers.ChoiceField(choices=[CargoEventKind.DROPOFF, CargoEventKind.PARTIAL_DROPOFF])
    lot_count = serializers.IntegerField(min_value=1, allow_null=True, required=False)
    qty = serializers.IntegerField(min_value=1, allow_null=True, required=False)
    recorded_at = serializers.DateTimeField()


class CargoDropOffEditInput(serializers.Serializer):
    """인계 수정. 고칠 칸만 보낸다. 종류, 물건, 정차는 못 바꾸고, 지우고 다시 입력한다."""

    version = serializers.IntegerField()
    lot_count = serializers.IntegerField(required=False, allow_null=True)
    qty = serializers.IntegerField(required=False, allow_null=True)
    recorded_at = serializers.DateTimeField(required=False)


class VersionInput(serializers.Serializer):
    """삭제 요청 주소의 ?version. 앱이 본 verion."""

    version = serializers.IntegerField()


class StatusShiftSerializer(ShiftSerializer):
    """현황의 근무. 뷰어는 사용자 목록을 못 보므로 기사 이름을 함께 준다."""

    driver_name = serializers.SerializerMethodField()

    class Meta(ShiftSerializer.Meta):
        fields = [*ShiftSerializer.Meta.fields, "driver_name"]

    def get_driver_name(self, shift):
        return display_name(shift.driver)


class StatusStopSerializer(serializers.ModelSerializer):
    """현황의 마지막 정차: 어디에, 언제 도착·출발."""

    class Meta:
        model = Stop
        fields = ["place", "arrived_at", "departed_at"]


class PeriodTotalSerializer(serializers.Serializer):
    """한 구간의 합계."""

    work_date = serializers.DateField()
    shift_type = serializers.CharField()
    run_count = serializers.IntegerField()
    cargo_event_count = serializers.IntegerField()
    product_lots = serializers.IntegerField()


class VehicleStatusSerializer(serializers.Serializer):
    """차 한 대의 지금 상태."""

    vehicle = serializers.UUIDField(source="vehicle.pk")
    shift = StatusShiftSerializer(allow_null=True)
    run_count = serializers.IntegerField()
    last_stop = StatusStopSerializer(allow_null=True)
    last_recorded_at = serializers.DateTimeField(allow_null=True)
    loaded = CargoSerializer(many=True)
    last_shift = StatusShiftSerializer(allow_null=True)


class StatusSerializer(serializers.Serializer):
    """현황 화면(설계서 13) 응답."""

    as_of = serializers.DateTimeField()
    period = PeriodTotalSerializer()
    previous = PeriodTotalSerializer()
    vehicles = VehicleStatusSerializer(many=True)


MAX_ANALYSIS_DAYS = 366


class AnalysisQuery(serializers.Serializer):
    """분석 조건. start·end는 근무 날짜(야간은 시작한 날), vehicle이 없으면 전체."""

    start = serializers.DateField()
    end = serializers.DateField()
    vehicle = serializers.PrimaryKeyRelatedField(queryset=Vehicle.objects.all(), required=False)

    def validate(self, attrs):
        days = (attrs["end"] - attrs["start"]).days
        if not 0 <= days < MAX_ANALYSIS_DAYS:
            raise serializers.ValidationError(
                f"기간은 시작일부터 {MAX_ANALYSIS_DAYS}일 안에서 골라 주세요.",
                code=ErrorCode.INVALID_PERIOD,
            )
        return attrs


class AnalysisSummarySerializer(serializers.Serializer):
    """분석 위쪽 숫자 칸."""

    run_count = serializers.IntegerField()
    work_days = serializers.IntegerField()
    cargo_event_count = serializers.IntegerField()
    product_lots = serializers.IntegerField()


class AnalysisCustomerSerializer(serializers.ModelSerializer):
    """분석에 보이는 고객사. 사용 중지된 고객사도 이름이 보이게 함께 준다."""

    class Meta:
        model = Customer
        fields = ["id", "name", "short_name", "color"]


class CustomerRowSerializer(serializers.Serializer):
    """고객사 한 곳의 숫자."""

    customer = AnalysisCustomerSerializer()
    cargo_event_count = serializers.IntegerField()
    product_lots = serializers.IntegerField()
    top_items = serializers.SerializerMethodField()
    cargo_count = serializers.IntegerField()
    visit_count = serializers.IntegerField()

    def get_top_items(self, row):
        return [{"name": name, "count": count} for name, count in row.top_items]


class CustomerAnalysisSerializer(serializers.Serializer):
    """고객사 탭(설계서 14) 응답."""

    summary = AnalysisSummarySerializer()
    customers = CustomerRowSerializer(many=True)


def _minutes(seconds):
    return round(seconds / 60)


class DriverRowSerializer(serializers.Serializer):
    """기사 한 명의 숫자. 시간은 분, 끝난 근무만."""

    driver = UserSummarySerializer()
    shift_count = serializers.IntegerField()
    day_shift_count = serializers.IntegerField()
    night_shift_count = serializers.IntegerField()
    work_days = serializers.IntegerField()
    run_count = serializers.IntegerField()
    cargo_event_count = serializers.IntegerField()
    work_minutes = serializers.SerializerMethodField()
    drive_minutes = serializers.SerializerMethodField()
    empty_minutes = serializers.SerializerMethodField()
    stay_minutes = serializers.SerializerMethodField()
    base_wait_minutes = serializers.SerializerMethodField()

    def get_work_minutes(self, row):
        return _minutes(row.work_seconds)

    def get_drive_minutes(self, row):
        return _minutes(row.time.drive)

    def get_empty_minutes(self, row):
        return _minutes(row.time.empty)

    def get_stay_minutes(self, row):
        return _minutes(row.time.stay)

    def get_base_wait_minutes(self, row):
        return _minutes(row.time.base_wait)


class DriverKmSerializer(serializers.Serializer):
    """차 한 대를 기사 한 명이 몬 km."""

    driver = UserSummarySerializer()
    km = serializers.IntegerField()
    shift_count = serializers.IntegerField()


class VehicleRowSerializer(serializers.Serializer):
    """차 한 대의 숫자. km는 끝난 근무의 계기판 km."""

    vehicle = serializers.SerializerMethodField()
    km = serializers.IntegerField()
    shift_count = serializers.IntegerField()
    work_days = serializers.IntegerField()
    run_count = serializers.IntegerField()
    drivers = DriverKmSerializer(many=True)

    def get_vehicle(self, row):
        return AnalysisVehicleSerializer(row.vehicle).data


class AnalysisPlaceSerializer(serializers.ModelSerializer):
    """분석에 보이는 거래처. 사용 중지된 곳도 이름이 보이게 함께 준다."""

    class Meta:
        model = Place
        fields = ["id", "short_name"]


class RouteSerializer(serializers.Serializer):
    """출발지 하나의 옮긴 횟수와 LOT."""

    place = AnalysisPlaceSerializer()
    count = serializers.IntegerField()
    lots = serializers.IntegerField()


class DestinationSerializer(RouteSerializer):
    """도착한 곳 하나와 출발지별 숫자."""

    origins = RouteSerializer(many=True)


class ItemRowSerializer(serializers.Serializer):
    """품목(공정) 한 줄."""

    name = serializers.CharField()
    cargo_event_count = serializers.IntegerField()
    qty = serializers.IntegerField()
    unit = serializers.CharField()


class CustomerDetailSerializer(serializers.Serializer):
    """고객사 상세(설계서 18) 응답. 시간은 분."""

    customer = AnalysisCustomerSerializer()
    cargo_event_count = serializers.IntegerField()
    product_lots = serializers.IntegerField()
    other_qty = serializers.SerializerMethodField()
    loaded_minutes = serializers.SerializerMethodField()
    daily = serializers.SerializerMethodField()
    destinations = DestinationSerializer(many=True)
    items = ItemRowSerializer(many=True)

    def get_other_qty(self, detail):
        return [{"item": item, "unit": unit, "qty": qty} for item, unit, qty in detail.other_qty]

    def get_loaded_minutes(self, detail):
        return _minutes(detail.loaded_seconds)

    def get_daily(self, detail):
        return [{"date": day, "cargo_event_count": count} for day, count in detail.daily]


class AnalysisVehicleSerializer(serializers.ModelSerializer):
    """분석에 보이는 차량: id와 "차종 이름"."""

    name = serializers.SerializerMethodField()

    class Meta:
        model = Vehicle
        fields = ["id", "name"]

    def get_name(self, vehicle):
        return f"{vehicle.model_name} {vehicle.name}".strip()


class ShiftLineSerializer(serializers.Serializer):
    """기사 상세의 근무 한 줄. km는 진행 중이면 null."""

    id = serializers.UUIDField(source="shift.pk")
    work_date = serializers.DateField(source="shift.work_date")
    shift_type = serializers.CharField(source="shift.shift_type")
    vehicle = AnalysisVehicleSerializer(source="shift.vehicle")
    started_at = serializers.DateTimeField(source="shift.started_at")
    ended_at = serializers.DateTimeField(source="shift.ended_at", allow_null=True)
    run_count = serializers.IntegerField()
    cargo_event_count = serializers.IntegerField()
    km = serializers.IntegerField(allow_null=True)
    handed_over = serializers.BooleanField()
    runs = serializers.SerializerMethodField()

    def get_runs(self, line):
        return [
            {
                "started_at": serializers.DateTimeField().to_representation(start),
                "ended_at": end and serializers.DateTimeField().to_representation(end),
            }
            for start, end in line.runs
        ]


class DriverDetailSerializer(DriverRowSerializer):
    """기사 상세(설계서 21) 응답. 시간은 분, km는 끝난 근무의 계기판 km."""

    km = serializers.IntegerField()
    daily = serializers.SerializerMethodField()
    shifts = ShiftLineSerializer(many=True)

    def get_daily(self, detail):
        return [
            {
                "date": day,
                "run_count": counts.run_count,
                "cargo_event_count": counts.cargo_event_count,
                "km": counts.km,
            }
            for day, counts in sorted(detail.daily.items())
        ]


class OdometerLineSerializer(serializers.ModelSerializer):
    """운행기록부 한 줄: 근무 하나의 계기판 km. 진행 중이면 end_km·km는 null."""

    driver = UserSummarySerializer()
    km = serializers.SerializerMethodField()

    class Meta:
        model = Shift
        fields = ["id", "work_date", "shift_type", "driver", "start_km", "end_km", "km"]

    def get_km(self, shift):
        if shift.ended_at is None or shift.end_km is None:
            return None
        return shift.end_km - shift.start_km


class VehicleDetailSerializer(VehicleRowSerializer):
    """차량 상세(설계서 22) 응답. 시간은 분, km는 끝난 근무의 계기판 km."""

    work_minutes = serializers.SerializerMethodField()
    drive_minutes = serializers.SerializerMethodField()
    empty_minutes = serializers.SerializerMethodField()
    stay_minutes = serializers.SerializerMethodField()
    base_wait_minutes = serializers.SerializerMethodField()
    daily = serializers.SerializerMethodField()
    logbook = OdometerLineSerializer(source="shifts", many=True)

    def get_work_minutes(self, detail):
        return _minutes(detail.work_seconds)

    def get_drive_minutes(self, detail):
        return _minutes(detail.time.drive)

    def get_empty_minutes(self, detail):
        return _minutes(detail.time.empty)

    def get_stay_minutes(self, detail):
        return _minutes(detail.time.stay)

    def get_base_wait_minutes(self, detail):
        return _minutes(detail.time.base_wait)

    def get_daily(self, detail):
        return [{"date": day, "km": km} for day, km in sorted(detail.daily_km.items())]
