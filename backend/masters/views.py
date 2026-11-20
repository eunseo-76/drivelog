"""마스터 데이터 API"""

from rest_framework import viewsets

from logbook.queries import find_vehicles_with_status

from .models import Customer, ItemType, Place, Process, Setting, Vehicle
from .serializers import (
    CustomerSerializer,
    ItemTypeSerializer,
    PlaceSerializer,
    ProcessSerializer,
    SettingSerializer,
    VehicleSerializer,
)


class CustomerViewSet(viewsets.ReadOnlyModelViewSet):
    """고객사 조회"""

    queryset = Customer.objects.all()
    serializer_class = CustomerSerializer


class VehicleViewSet(viewsets.ReadOnlyModelViewSet):
    """차량 조회. 근무 중인지와 마지막 종료 km를 함께 돌려준다."""

    queryset = Vehicle.objects.all()
    serializer_class = VehicleSerializer

    def get_queryset(self):
        return find_vehicles_with_status()


class ItemTypeViewSet(viewsets.ReadOnlyModelViewSet):
    """품목 조회"""

    queryset = ItemType.objects.all()
    serializer_class = ItemTypeSerializer


class ProcessViewSet(viewsets.ReadOnlyModelViewSet):
    """공정 조회"""

    queryset = Process.objects.all()
    serializer_class = ProcessSerializer


class SettingViewSet(viewsets.ReadOnlyModelViewSet):
    """설정값 조회"""

    queryset = Setting.objects.all()
    serializer_class = SettingSerializer


class PlaceViewSet(viewsets.ReadOnlyModelViewSet):
    """거래처 조회. 연결 고객사를 함께 돌려준다."""

    queryset = Place.objects.prefetch_related("customer_links")
    serializer_class = PlaceSerializer
