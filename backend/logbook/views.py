"""운행 기록 API."""

from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.permissions import DjangoModelPermissions
from rest_framework.response import Response

from . import services
from .models import Shift
from .serializers import ShiftEndInput, ShiftSerializer, ShiftStartInput


def _validated(input_class, request):
    """요청 본문을 받는 포맷으로 검사하고 값을 돌려준다."""
    serializer = input_class(data=request.data)
    serializer.is_valid(raise_exception=True)
    return serializer.validated_data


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
