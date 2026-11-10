"""운행 기록 API의 JSON 포맷"""

from rest_framework import serializers

from logbook.models import ArriveSource, DepartSource, Run, Shift, Stop
from masters.models import Place, Vehicle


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


class OwnShiftField(serializers.PrimaryKeyRelatedField):
    """로그인 한 기사의 근무만 고를 수 있는 필드."""

    def get_queryset(self):
        return Shift.objects.filter(driver=self.context["request"].user)


class StopSerializer(serializers.ModelSerializer):
    """정차. 응답용."""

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
        ]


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
