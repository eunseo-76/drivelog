"""마스터 데이터 API의 JSON 모양"""

from rest_framework import serializers

from .models import Customer, ItemType, Process, Setting, Vehicle


class CustomerSerializer(serializers.ModelSerializer):
    """고객사. 앱의 고객사 칩."""

    class Meta:
        model = Customer
        fields = ["id", "name", "short_name", "color", "active"]


class VehicleSerializer(serializers.ModelSerializer):
    """차량."""

    class Meta:
        model = Vehicle
        fields = ["id", "name", "model_name", "plate_no", "active"]


class ItemTypeSerializer(serializers.ModelSerializer):
    """품목"""

    class Meta:
        model = ItemType
        fields = ["id", "name", "unit", "is_product", "sort_order", "active"]


class ProcessSerializer(serializers.ModelSerializer):
    """공정"""

    class Meta:
        model = Process
        fields = ["id", "name", "sort_order", "active"]


class SettingSerializer(serializers.ModelSerializer):
    """설정값"""

    class Meta:
        model = Setting
        fields = ["key", "value"]
