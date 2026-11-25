"""마스터 데이터 API. 읽기는 로그인한 누구나, 추가·수정은 add·change 권한(관리자 그룹)만."""

from rest_framework import mixins, status, viewsets
from rest_framework.permissions import DjangoModelPermissions
from rest_framework.response import Response

from logbook.queries import find_vehicles_with_status

from . import services
from .models import Customer, ItemType, Place, Process, Setting, Vehicle
from .serializers import (
    CustomerInput,
    CustomerSerializer,
    ItemTypeInput,
    ItemTypeSerializer,
    PlaceInput,
    PlaceSerializer,
    ProcessInput,
    ProcessSerializer,
    SettingSerializer,
    VehicleInput,
    VehicleSerializer,
)


class MasterViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    """기준 정보 공통: 목록, 추가(POST), 고칠 칸만 수정(PATCH). 지우지 않고 active=False로 끈다."""

    permission_classes = [DjangoModelPermissions]
    http_method_names = ["get", "post", "patch", "head", "options"]
    input_class = None

    def create(self, request):
        data = self._validated(request)
        obj = self.create_master(data)
        return Response(self.output(obj), status=status.HTTP_201_CREATED)

    def partial_update(self, request, pk=None):
        instance = self.get_object()
        data = self._validated(request, instance)
        obj = self.edit_master(instance, data)
        return Response(self.output(obj))

    def _validated(self, request, instance=None):
        """입력 검사. 수정이면 보낸 칸만 검사하고, 이름 중복 검사에서 자기 자신은 뺀다."""
        serializer = self.input_class(instance, data=request.data, partial=instance is not None)
        serializer.is_valid(raise_exception=True)
        return serializer.validated_data

    def create_master(self, data):
        """추가. 모델마다 규칙이 있으면 바꿔 쓴다."""
        return services.create_master(self.queryset.model, **data)

    def edit_master(self, instance, data):
        """수정. 모델마다 규칙이 있으면 바꿔 쓴다."""
        return services.edit_master(instance, **data)

    def output(self, obj):
        """응답 JSON. 목록 조회와 같은 모양."""
        return self.get_serializer(obj).data


class CustomerViewSet(MasterViewSet):
    """고객사"""

    queryset = Customer.objects.all()
    serializer_class = CustomerSerializer
    input_class = CustomerInput


class VehicleViewSet(MasterViewSet):
    """차량. 근무 중인지와 마지막 종료 km를 함께 돌려준다."""

    queryset = Vehicle.objects.all()
    serializer_class = VehicleSerializer
    input_class = VehicleInput

    def get_queryset(self):
        return find_vehicles_with_status()

    def edit_master(self, instance, data):
        return services.edit_vehicle(instance, **data)

    def output(self, obj):
        # 근무 중 여부·마지막 km는 조회 때 계산하는 값이라 다시 읽어 온다.
        return super().output(self.get_queryset().get(pk=obj.pk))


class ItemTypeViewSet(MasterViewSet):
    """품목"""

    queryset = ItemType.objects.all()
    serializer_class = ItemTypeSerializer
    input_class = ItemTypeInput

    def create_master(self, data):
        return services.create_sorted(ItemType, **data)


class ProcessViewSet(MasterViewSet):
    """공정"""

    queryset = Process.objects.all()
    serializer_class = ProcessSerializer
    input_class = ProcessInput

    def create_master(self, data):
        return services.create_sorted(Process, **data)


class SettingViewSet(viewsets.ReadOnlyModelViewSet):
    """설정값 조회"""

    queryset = Setting.objects.all()
    serializer_class = SettingSerializer


class PlaceViewSet(MasterViewSet):
    """거래처. 연결 고객사를 함께 돌려준다."""

    queryset = Place.objects.prefetch_related("customer_links")
    serializer_class = PlaceSerializer
    input_class = PlaceInput

    def create_master(self, data):
        return services.create_place(**data)

    def edit_master(self, instance, data):
        return services.edit_place(instance, **data)

    def output(self, obj):
        return super().output(Place.objects.prefetch_related("customer_links").get(pk=obj.pk))
