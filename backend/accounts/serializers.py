"""사용자의 API JSON 형태."""

import re

from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError as DjangoValidationError
from rest_framework import serializers

from core.errors import ErrorCode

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
        return display_name(user)

    def get_permissions(self, user):
        return sorted(user.get_all_permissions())


class UserSummarySerializer(serializers.ModelSerializer):
    """다른 사용자 한 줄. 기사 고르기 같은 목록에 쓴다."""

    name = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = ["id", "name"]

    def get_name(self, user):
        return display_name(user)


def display_name(user):
    """화면에 보일 이름. 성·이름이 없으면 아이디."""
    return f"{user.last_name}{user.first_name}" or user.username


class PasswordChangeInput(serializers.Serializer):
    """비밀번호 변경. 현재 비밀번호가 맞아야 하고, 새 비밀번호는 8자 이상 + 영문과 숫자를 섞어서."""

    current_password = serializers.CharField()
    new_password = serializers.CharField()

    def validate_current_password(self, value):
        if not self.context["user"].check_password(value):
            raise serializers.ValidationError(
                "현재 비밀번호가 맞지 않습니다.", code=ErrorCode.WRONG_PASSWORD
            )
        return value

    def validate_new_password(self, value):
        problems = []
        try:
            validate_password(value, self.context["user"])
        except DjangoValidationError as e:
            problems += e.messages
        if not (re.search(r"[A-Za-z]", value) and re.search(r"\d", value)):
            problems.append("영문과 숫자를 섞어 주세요.")
        if problems:
            raise serializers.ValidationError(" ".join(problems), code=ErrorCode.WEAK_PASSWORD)
        return value
