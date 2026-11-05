"""마스터 데이터 API"""

from rest_framework import viewsets

from .models import Customer, ItemType, Process, Setting, Vehicle
from .serializers import (
    CustomerSerializer,
    ItemTypeSerializer,
    ProcessSerializer,
    SettingSerializer,
    VehicleSerializer,
)


class CustomerViewSet(viewsets.ReadOnlyModelViewSet):
    """고객사 조회"""

    queryset = Customer.objects.all()
    serializer_class = CustomerSerializer


class VehicleViewSet(viewsets.ReadOnlyModelViewSet):
    """차량 조회"""

    queryset = Vehicle.objects.all()
    serializer_class = VehicleSerializer


class ItemtypeViewSet(viewsets.ReadOnlyModelViewSet):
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
