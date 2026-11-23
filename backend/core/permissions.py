from rest_framework.permissions import BasePermission, DjangoModelPermissions


class ModelPermissionsWithView(DjangoModelPermissions):
    """읽기(GET)에도 view_ 권한을 요구한다. DRF 기본은 읽기를 검사하지 않는다."""

    perms_map = {
        **DjangoModelPermissions.perms_map,
        "GET": ["%(app_label)s.view_%(model_name)s"],
        "HEAD": ["%(app_label)s.view_%(model_name)s"],
    }


def require_permission(name):
    """권한 이름 하나('앱.코드명')를 요구하는 권한 클래스를 만든다. 모델에 묶이지 않은 메뉴 권한용."""

    class _RequirePermission(BasePermission):
        def has_permission(self, request, view):
            return request.user.has_perm(name)

    return _RequirePermission
