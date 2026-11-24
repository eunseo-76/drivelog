"""로그인/로그아웃, 사용자 목록 API."""

from knox.views import LoginView as KnoxLoginView
from rest_framework import mixins, status, viewsets
from rest_framework.authtoken.serializers import AuthTokenSerializer
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from core.permissions import ModelPermissionsWithView

from . import services
from .models import User
from .serializers import PasswordChangeInput, UserSummarySerializer


class LoginView(KnoxLoginView):
    """아이디, 비밀번호를 받아 이 기기용 토큰을 준다."""

    authentication_classes = []
    permission_classes = [AllowAny]

    def post(self, request, format=None):
        serializer = AuthTokenSerializer(data=request.data, context={"request": request})
        serializer.is_valid(raise_exception=True)
        request.user = serializer.validated_data["user"]
        return super().post(request, format=format)


class UserViewSet(mixins.ListModelMixin, viewsets.GenericViewSet):
    """사용자 목록. 퇴사(비활성) 계정은 뺀다. ?group=driver면 그 그룹만."""

    queryset = User.objects.filter(is_active=True).order_by("last_name", "first_name", "username")
    serializer_class = UserSummarySerializer
    permission_classes = [ModelPermissionsWithView]

    def get_queryset(self):
        users = super().get_queryset()
        group = self.request.query_params.get("group")
        return users.filter(groups__name=group) if group else users


class PasswordChangeView(APIView):
    """내 비밀번호를 바꾼다. 다른 기기의 토큰은 지우고, 지금 기기는 그대로 로그인 상태."""

    permission_classes = [IsAuthenticated]

    def post(self, request):
        serializer = PasswordChangeInput(data=request.data, context={"user": request.user})
        serializer.is_valid(raise_exception=True)
        services.change_password(
            request.user, serializer.validated_data["new_password"], keep_token=request.auth
        )
        return Response(status=status.HTTP_204_NO_CONTENT)
