"""운행 기록 API의 JSON 포맷"""

from rest_framework import serializers

from logbook.models import Shift
from masters.models import Vehicle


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
