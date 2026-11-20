from rest_framework.permissions import DjangoModelPermissions


class LogbookPermissions(DjangoModelPermissions):
    """운행 기록 권한. 삭제는 soft delete(deleted_at을 채우는 수정)라 change 권한으로 친다.

    delete 권한은 누구에게도 X.
    """

    perms_map = {
        **DjangoModelPermissions.perms_map,
        "DELETE": ["%(app_label)s.change_%(model_name)s"],
    }


def can_view_all_logbook(user):
    """다른 기사의 운행 기록까지 볼 수 있는지. 읽기 범위 검사는 이 함수 한 곳에서."""
    return user.has_perm("logbook.view_all_logbook")
