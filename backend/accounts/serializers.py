"""사용자의 API JSON 형태."""

from rest_framework import serializers

from .models import User


class UserSerializer(serializers.ModelSerializer):
    """로그인 한 사용자. 앱의 계정 고르기 화면과 메뉴 권한에 쓴다."""

    name = serializers.SerializerMethodField()
    groups = serializers.SlugRelatedField(many=True, read_only=True, slug_field="name")
    permissions = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = ["id", "username", "name", "groups", "permissions"]

    def get_name(self, user):
        return f"{user.last_name}{user.first_name}" or user.username

    def get_permissions(self, user):
        return sorted(user.get_all_permissions())
