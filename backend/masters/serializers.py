"""마스터 데이터 API의 JSON 모양"""

from rest_framework import serializers

from .models import Customer, CustomerPlace, ItemType, Place, Process, Setting, Vehicle


class CustomerSerializer(serializers.ModelSerializer):
    """고객사. 앱의 고객사 칩."""

    class Meta:
        model = Customer
        fields = ["id", "name", "short_name", "color", "active"]


class VehicleSerializer(serializers.ModelSerializer):
    """차량. 근무 시작 화면용 상태(in_use, last_end_km)를 함께 돌려준다."""

    in_use = serializers.BooleanField(read_only=True)
    last_end_km = serializers.IntegerField(read_only=True, allow_null=True)

    class Meta:
        model = Vehicle
        fields = ["id", "name", "model_name", "plate_no", "active", "in_use", "last_end_km"]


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


class CustomerLinkSerializer(serializers.ModelSerializer):
    """거래처에 연결된 고객사와 기본 여부."""

    class Meta:
        model = CustomerPlace
        fields = ["customer", "is_default"]


class PlaceSerializer(serializers.ModelSerializer):
    """거래처. 도착 추천용 좌표와 인수용 고객사 칩"""

    customer_links = CustomerLinkSerializer(many=True, read_only=True)

    class Meta:
        model = Place
        fields = [
            "id",
            "name",
            "short_name",
            "address",
            "latitude",
            "longitude",
            "radius_m",
            "is_base",
            "building",
            "active",
            "customer_links",
        ]
        extra_kwargs = {
            "latitude": {"coerce_to_string": False},
            "longitude": {"coerce_to_string": False},
        }


class VehicleInput(serializers.ModelSerializer):
    """차량 추가·수정 입력"""

    class Meta:
        model = Vehicle
        fields = ["name", "model_name", "plate_no", "active"]


class CustomerInput(serializers.ModelSerializer):
    """고객사 추가·수정 입력"""

    class Meta:
        model = Customer
        fields = ["name", "short_name", "color", "active"]


class ItemTypeInput(serializers.ModelSerializer):
    """품목 추가·수정 입력. 순서는 /admin에서."""

    class Meta:
        model = ItemType
        fields = ["name", "unit", "is_product", "active"]


class ProcessInput(serializers.ModelSerializer):
    """공정 추가·수정 입력. 순서는 /admin에서."""

    class Meta:
        model = Process
        fields = ["name", "active"]


class CustomerLinkInput(serializers.Serializer):
    """거래처에 연결할 고객사 하나"""

    customer = serializers.PrimaryKeyRelatedField(queryset=Customer.objects.all())
    is_default = serializers.BooleanField(default=False)


class PlaceInput(serializers.ModelSerializer):
    """거래처 추가·수정 입력. 좌표·반경은 /admin에서."""

    customer_links = CustomerLinkInput(many=True, required=False)

    class Meta:
        model = Place
        fields = [
            "name",
            "short_name",
            "address",
            "building",
            "is_base",
            "active",
            "customer_links",
        ]
