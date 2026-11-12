"""API 오류를 {"errors": [{"field", "code", "message"}]} 모양으로 바꾼다. DRF가 오류가 날 때마다 호출한다."""

from django.core.exceptions import NON_FIELD_ERRORS
from django.core.exceptions import PermissionDenied as DjangoPermissionDenied
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import IntegrityError
from django.http import Http404
from rest_framework import exceptions, status
from rest_framework.fields import get_error_detail
from rest_framework.response import Response
from rest_framework.settings import api_settings
from rest_framework.views import exception_handler

from core.errors import ErrorCode

NON_FIELD_KEYS = {NON_FIELD_ERRORS, api_settings.NON_FIELD_ERRORS_KEY}
CONSTRAINT_CODES = {
    "shifts_one_open_per_vehicle": ErrorCode.OPEN_SHIFT_EXISTS,
    "shifts_one_open_per_driver": ErrorCode.OPEN_SHIFT_EXISTS,
    "stops_one_open_per_shift": ErrorCode.OPEN_STOP_EXISTS,
    "cargo_events_one_dropoff_per_cargo": ErrorCode.CARGO_ALREADY_DROPPED,
}


def api_exception_handler(exc, context):
    """모든 API 오류를 정해진 모양으로 바꾼다."""
    if isinstance(exc, IntegrityError):
        return _conflict(exc)
    if isinstance(exc, DjangoValidationError):
        exc = exceptions.ValidationError(detail=get_error_detail(exc))
    elif isinstance(exc, Http404):
        exc = exceptions.NotFound()
    elif isinstance(exc, DjangoPermissionDenied):
        exc = exceptions.PermissionDenied()

    response = exception_handler(exc, context)
    if response is None:
        return None
    response.data = {"errors": _flatten(exc.get_full_details())}
    return response


def _flatten(detail, field=None):
    """필드마다 겹겹이 들어 있는 오류를 한 줄짜리 목록으로 펼친다."""
    if isinstance(detail, list):
        return [error for item in detail for error in _flatten(item, field)]
    if "message" in detail and "code" in detail:
        return [{"field": field, "code": detail["code"], "message": detail["message"]}]
    errors = []
    for key, value in detail.items():
        name = None if key in NON_FIELD_KEYS else (f"{field}.{key}" if field else key)
        errors += _flatten(value, name)
    return errors


def _conflict(exc):
    """DB 제약 위반을 409로 바꾼다. 아는 제약이면 그 코드를 쓴다."""
    constraint = getattr(getattr(exc.__cause__, "diag", None), "constraint_name", None)
    code = CONSTRAINT_CODES.get(constraint, ErrorCode.CONFLICT)
    error = {
        "field": None,
        "code": code,
        "message": "다른 기록과 충돌합니다. 새로고침한 뒤 다시 시도해 주세요.",
    }
    return Response({"errors": [error]}, status=status.HTTP_409_CONFLICT)


class Conflict(exceptions.APIException):
    """서버의 지금 상태와 부딪히는 요청(409).

    DB 제약 위반은 핸들러가 409로 바꿈.
    그 외, 다른 사용자가 만든 id로 재전송했을 때 등의 경우를 처리하기 위한 클래스
    """

    status_code = 409
    default_detail = "요청이 현재 데이터와 충돌합니다."
    default_code = ErrorCode.CONFLICT
