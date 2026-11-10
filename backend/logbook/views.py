"""운행 기록 API."""

from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.permissions import DjangoModelPermissions
from rest_framework.response import Response

from . import services
from .models import Run, Shift, Stop
from .serializers import (
    RunSerializer,
    ShiftEndInput,
    ShiftSerializer,
    ShiftStartInput,
    StopArriveInput,
    StopDepartInput,
    StopSerializer,
)


def _validated(input_class, request):
    """요청 본문을 받는 포맷으로 검사하고 값을 돌려준다."""
    serializer = input_class(data=request.data, context={"request": request})
    serializer.is_valid(raise_exception=True)
    return serializer.validated_data


def _filter_by_shift(queryset, request):
    """주소에 ?shift=근무id가 있으면 그 근무의 것만 남긴다."""
    shift_id = request.query_params.get("shift")
    return queryset.filter(shift_id=shift_id) if shift_id else queryset


class ShiftViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    """근무. 자기 근무만 보고, 시작·종료한다."""

    serializer_class = ShiftSerializer
    permission_classes = [DjangoModelPermissions]

    def get_queryset(self):
        return Shift.objects.filter(driver=self.request.user).select_related("vehicle")

    def create(self, request):
        data = _validated(ShiftStartInput, request)
        shift = services.start_shift(user=request.user, **data)
        return Response(ShiftSerializer(shift).data, status=status.HTTP_201_CREATED)

    @action(detail=True, methods=["post"])
    def end(self, request, pk=None):
        data = _validated(ShiftEndInput, request)
        shift = services.end_shift(shift=self.get_object(), **data)
        return Response(ShiftSerializer(shift).data)


class StopViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    """정차. 자기 근무의 정차만 보고, 도착/출발한다."""

    serializer_class = StopSerializer
    permission_classes = [DjangoModelPermissions]

    def get_queryset(self):
        stops = Stop.objects.filter(shift__driver=self.request.user)
        return _filter_by_shift(stops, self.request)

    def create(self, request):
        data = _validated(StopArriveInput, request)
        stop = services.arrive(user=request.user, **data)
        return Response(StopSerializer(stop).data, status=status.HTTP_201_CREATED)

    @action(detail=True, methods=["post"])
    def depart(self, request, pk=None):
        data = _validated(StopDepartInput, request)
        stop = services.depart(user=request.user, stop=self.get_object(), **data)
        return Response(StopSerializer(stop).data)


class RunViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    """회차. 읽기만. 서버가 도착, 출발을 보고 만든다."""

    serializer_class = RunSerializer
    permission_classes = [DjangoModelPermissions]

    def get_queryset(self):
        runs = Run.objects.filter(shift__driver=self.request.user)
        return _filter_by_shift(runs, self.request)
