"""계정 쓰기(비밀번호 변경 등)."""

from knox.models import AuthToken


def change_password(user, new_password, keep_token):
    """비밀번호를 바꾸고, keep_token(지금 쓰는 기기의 토큰)을 뺀 나머지 기기는 로그아웃시킨다."""
    user.set_password(new_password)
    user.save(update_fields=["password"])
    AuthToken.objects.filter(user=user).exclude(pk=keep_token.pk).delete()
