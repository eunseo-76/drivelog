"""운행 기록 API."""

from django.contrib.auth import get_user_model
from django.shortcuts import get_object_or_404
from django.utils import timezone
from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import NotFound, PermissionDenied
from rest_framework.permissions import SAFE_METHODS
from rest_framework.response import Response
from rest_framework.views import APIView

from core.permissions import require_permission
from logbook import analysis, queries
from masters.models import Customer, Vehicle

from . import services
from .models import Cargo, CargoEvent, CargoEventKind, Run, Shift, Stop
from .permissions import LogbookPermissions, can_view_all_logbook
from .serializers import (
    AnalysisQuery,
    CargoDropOffEditInput,
    CargoDropOffInput,
    CargoPickUpEditInput,
    CargoPickUpInput,
    CargoSerializer,
    CustomerAnalysisSerializer,
    CustomerDetailSerializer,
    DriverDetailSerializer,
    DriverRowSerializer,
    RunSerializer,
    ShiftEditInput,
    ShiftEndInput,
    ShiftListQuery,
    ShiftListSerializer,
    ShiftSerializer,
    ShiftStartInput,
    StatusSerializer,
    StopArriveInput,
    StopDepartInput,
    StopEditInput,
    StopSerializer,
    VehicleDetailSerializer,
    VehicleRowSerializer,
    VersionInput,
)


def _validated(input_class, request):
    """요청 본문을 받는 포맷으로 검사하고 값을 돌려준다."""
    serializer = input_class(data=request.data, context={"request": request})
    serializer.is_valid(raise_exception=True)
    return serializer.validated_data


def _validated_query(input_class, request):
    """주소의 ?이름=값을 검사하고 돌려준다. 본문 없는 DELETE 요청용."""
    serializer = input_class(data=request.query_params)
    serializer.is_valid(raise_exception=True)
    return serializer.validated_data


def _filter_by_shift(queryset, request):
    """주소에 ?shift=근무id가 있으면 그 근무의 것만 남긴다."""
    shift_id = request.query_params.get("shift")
    return queryset.filter(shift_id=shift_id) if shift_id else queryset


class ShiftViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    """근무. 시작·종료는 자기 근무만. 보기는 권한에 따라 다른 기사의 근무도."""

    serializer_class = ShiftSerializer
    permission_classes = [LogbookPermissions]

    def get_queryset(self):
        if self.request.method in SAFE_METHODS:
            shifts = queries.find_visible_shifts(self.request.user)
        else:
            # 쓰기는 자기 근무만. 대표의 수정은 ✎를 만들 때 넓힌다.
            shifts = Shift.objects.filter(driver=self.request.user)
        return shifts.select_related("vehicle")

    def _filtered_shifts(self):
        """?driver=, ?vehicle=, ?month=, ?open= 조건의 근무. 남의 근무를 권한 없이 찾으면 403."""
        query = _validated_query(ShiftListQuery, self.request)
        driver = query.get("driver")
        user = self.request.user
        if driver not in (None, user.pk) and not can_view_all_logbook(user):
            raise PermissionDenied
        return queries.find_shifts(
            user,
            driver=driver,
            vehicle=query.get("vehicle"),
            month=query.get("month"),
            only_open=query.get("open", False),
        ).select_related("vehicle")

    def list(self, request):
        return Response(ShiftListSerializer(self._filtered_shifts(), many=True).data)

    @action(detail=False, methods=["get"])
    def latest(self, request):
        """조건에 맞는 가장 최근 근무. 없으면 404."""
        shift = self._filtered_shifts().first()
        if shift is None:
            raise NotFound
        return Response(ShiftSerializer(shift).data)

    @action(detail=True, methods=["get"])
    def adjacent(self, request, pk=None):
        """목록과 같은 조건에서 바로 앞·뒤 근무의 id. 없으면 null."""
        previous, following = queries.find_adjacent_shifts(
            self.get_object(), self._filtered_shifts()
        )
        return Response(
            {
                "previous": previous and str(previous.pk),
                "next": following and str(following.pk),
            }
        )

    def create(self, request):
        data = _validated(ShiftStartInput, request)
        shift, created = services.start_shift(user=request.user, **data)
        return Response(
            ShiftSerializer(shift).data,
            status=status.HTTP_201_CREATED if created else status.HTTP_200_OK,
        )

    @action(detail=True, methods=["post"])
    def end(self, request, pk=None):
        data = _validated(ShiftEndInput, request)
        shift = services.end_shift(shift=self.get_object(), **data)
        return Response(ShiftSerializer(shift).data)

    def partial_update(self, request, pk=None):
        data = _validated(ShiftEditInput, request)
        shift = services.edit_shift(shift=self.get_object(), **data)
        return Response(ShiftSerializer(shift).data)

    @action(detail=True, methods=["get"])
    def logbook(self, request, pk=None):
        data = queries.find_shift_logbook(self.get_object())
        return Response(
            {
                "shift": ShiftSerializer(data.shift).data,
                "runs": RunSerializer(data.runs, many=True).data,
                "stops": StopSerializer(data.stops, many=True).data,
                "cargos": CargoSerializer(data.cargos, many=True).data,
            }
        )

    def destroy(self, request, pk=None):
        version = _validated_query(VersionInput, request)["version"]
        services.cancel_shift(user=request.user, shift=self.get_object(), version=version)
        return Response(status=status.HTTP_204_NO_CONTENT)


class StopViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    """정차. 자기 근무의 정차만 보고, 도착/출발한다."""

    serializer_class = StopSerializer
    permission_classes = [LogbookPermissions]

    def get_queryset(self):
        stops = Stop.objects.filter(shift__driver=self.request.user)
        return _filter_by_shift(stops, self.request)

    def create(self, request):
        data = _validated(StopArriveInput, request)
        stop, created = services.arrive(user=request.user, **data)
        return Response(
            StopSerializer(stop).data,
            status=status.HTTP_201_CREATED if created else status.HTTP_200_OK,
        )

    @action(detail=True, methods=["post"])
    def depart(self, request, pk=None):
        data = _validated(StopDepartInput, request)
        stop = services.depart(user=request.user, stop=self.get_object(), **data)
        return Response(StopSerializer(stop).data)

    def partial_update(self, request, pk=None):
        data = _validated(StopEditInput, request)
        stop = services.edit_stop(stop=self.get_object(), **data)
        return Response(StopSerializer(stop).data)

    def destroy(self, request, pk=None):
        version = _validated_query(VersionInput, request)["version"]
        services.delete_stop(user=request.user, stop=self.get_object(), version=version)
        return Response(status=status.HTTP_204_NO_CONTENT)


class RunViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    """회차. 읽기만. 서버가 도착, 출발을 보고 만든다."""

    serializer_class = RunSerializer
    permission_classes = [LogbookPermissions]

    def get_queryset(self):
        runs = Run.objects.filter(shift__driver=self.request.user)
        return _filter_by_shift(runs, self.request)


class CargoViewSet(mixins.ListModelMixin, mixins.RetrieveModelMixin, viewsets.GenericViewSet):
    """물건. 인수하고, 내 물건과 차에 실린 물건을 본다."""

    serializer_class = CargoSerializer
    permission_classes = [LogbookPermissions]

    def get_queryset(self):
        shift_id = self.request.query_params.get("shift")
        if shift_id:
            shift = get_object_or_404(Shift, pk=shift_id, driver=self.request.user)
            cargos = queries.find_shift_cargos(shift)
        else:
            cargos = queries.find_driver_cargos(self.request.user)
        return queries.with_events(cargos)

    def create(self, request):
        data = _validated(CargoPickUpInput, request)
        cargo, created = services.pick_up(user=request.user, **data)
        return Response(
            CargoSerializer(cargo).data,
            status=status.HTTP_201_CREATED if created else status.HTTP_200_OK,
        )

    @action(detail=False, methods=["get"])
    def loaded(self, request):
        vehicle = get_object_or_404(Vehicle, pk=request.query_params.get("vehicle"))
        cargos = queries.with_events(queries.find_loaded_cargos(vehicle))
        return Response(CargoSerializer(cargos, many=True).data)

    def _own_cargo(self):
        """고치기·지우기는 내가 인수한 물건만. 다른 기사가 실은 물건을 인계만 했다면 못 고친다."""
        return get_object_or_404(Cargo, pk=self.kwargs["pk"], created_by=self.request.user)

    def partial_update(self, request, pk=None):
        data = _validated(CargoPickUpEditInput, request)
        cargo = services.edit_pick_up(cargo=self._own_cargo(), **data)
        return Response(CargoSerializer(cargo).data)

    def destroy(self, request, pk=None):
        version = _validated_query(VersionInput, request)["version"]
        services.delete_pick_up(user=request.user, cargo=self._own_cargo(), version=version)
        return Response(status=status.HTTP_204_NO_CONTENT)


class CargoEventViewSet(viewsets.GenericViewSet):
    """인계. 응답으로 인계 후의 물건 상태를 돌려준다."""

    serializer_class = CargoSerializer
    permission_classes = [LogbookPermissions]

    def get_queryset(self):
        return CargoEvent.objects.filter(
            stop__shift__driver=self.request.user,
            kind__in=[CargoEventKind.DROPOFF, CargoEventKind.PARTIAL_DROPOFF],
        )

    def create(self, request):
        data = _validated(CargoDropOffInput, request)
        event, created = services.drop_off(user=request.user, **data)
        return Response(
            CargoSerializer(event.cargo).data,
            status=status.HTTP_201_CREATED if created else status.HTTP_200_OK,
        )

    def partial_update(self, request, pk=None):
        data = _validated(CargoDropOffEditInput, request)
        event = services.edit_drop_off(event=self.get_object(), **data)
        return Response(CargoSerializer(event.cargo).data)

    def destroy(self, request, pk=None):
        version = _validated_query(VersionInput, request)["version"]
        services.delete_drop_off(user=request.user, event=self.get_object(), version=version)
        return Response(status=status.HTTP_204_NO_CONTENT)


class StatusView(APIView):
    """현황(설계서 13). 지금 구간·지난 구간 합계와 차량마다의 상태."""

    permission_classes = [require_permission("logbook.view_status")]

    def get(self, request):
        return Response(StatusSerializer(queries.find_status(timezone.now())).data)


def _analysis_filter(request):
    """?start=&end=&vehicle=를 검사해 분석 조건으로 바꾼다."""
    query = _validated_query(AnalysisQuery, request)
    return analysis.AnalysisFilter(
        start=query["start"], end=query["end"], vehicle=query.get("vehicle")
    )


class CustomerAnalysisView(APIView):
    """분석 · 고객사 탭(설계서 14)."""

    permission_classes = [require_permission("logbook.view_analysis")]

    def get(self, request):
        data = analysis.find_customer_analysis(_analysis_filter(request))
        return Response(CustomerAnalysisSerializer(data).data)


class DriverAnalysisView(APIView):
    """분석 · 기사 탭(설계서 16). 기사 상세 권한이 있어야 본다."""

    permission_classes = [require_permission("logbook.view_driver_detail")]

    def get(self, request):
        rows = analysis.find_driver_analysis(_analysis_filter(request))
        return Response({"drivers": DriverRowSerializer(rows, many=True).data})


class VehicleAnalysisView(APIView):
    """분석 · 차량 탭(설계서 17)."""

    permission_classes = [require_permission("logbook.view_analysis")]

    def get(self, request):
        rows = analysis.find_vehicle_analysis(_analysis_filter(request))
        return Response({"vehicles": VehicleRowSerializer(rows, many=True).data})


class CustomerDetailView(APIView):
    """분석 · 고객사 상세(설계서 18). 사용 중지된 고객사도 본다."""

    permission_classes = [require_permission("logbook.view_analysis")]

    def get(self, request, pk):
        customer = get_object_or_404(Customer, pk=pk)
        detail = analysis.find_customer_detail(_analysis_filter(request), customer)
        return Response(CustomerDetailSerializer(detail).data)


class DriverDetailView(APIView):
    """분석 · 기사 상세(설계서 21). 기사 상세 권한이 있어야 본다. 퇴사한 기사도 본다."""

    permission_classes = [require_permission("logbook.view_driver_detail")]

    def get(self, request, pk):
        driver = get_object_or_404(get_user_model(), pk=pk)
        detail = analysis.find_driver_detail(_analysis_filter(request), driver)
        return Response(DriverDetailSerializer(detail).data)


class VehicleDetailView(APIView):
    """분석 · 차량 상세(설계서 22). 사용 중지된 차량도 본다."""

    permission_classes = [require_permission("logbook.view_analysis")]

    def get(self, request, pk):
        vehicle = get_object_or_404(Vehicle, pk=pk)
        detail = analysis.find_vehicle_detail(_analysis_filter(request), vehicle)
        return Response(VehicleDetailSerializer(detail).data)
