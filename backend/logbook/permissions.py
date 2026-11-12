from rest_framework.permissions import DjangoModelPermissions


class LogbookPermissions(DjangoModelPermissions):
    """운행 기록 권한. 삭제는 soft delete(deleted_at을 채우는 수정)라 change 권한으로 친다.

    delete 권한은 누구에게도 X.
    """

    perms_map = {
        **DjangoModelPermissions.perms_map,
        "DELETE": ["%(app_label)s.change_%(model_name)s"],
    }
