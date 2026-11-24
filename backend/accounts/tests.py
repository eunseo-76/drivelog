import pytest
from django.contrib.auth.models import Group, Permission
from rest_framework.test import APIClient


def _client(user):
    client = APIClient()
    client.force_authenticate(user)
    return client


@pytest.fixture
def drivers(django_user_model):
    group = Group.objects.create(name="driver")
    users = []
    for username, last_name, active in [
        ("kim", "김", True),
        ("an", "안", True),
        ("park", "박", False),
    ]:
        user = django_user_model.objects.create_user(
            username=username, password="test", last_name=last_name, is_active=active
        )
        user.groups.add(group)
        users.append(user)
    return users


@pytest.fixture
def owner(django_user_model):
    user = django_user_model.objects.create_user(username="kang", password="test", last_name="강")
    group = Group.objects.create(name="admin")
    group.permissions.add(Permission.objects.get(codename="view_user"))
    user.groups.add(group)
    return user


@pytest.mark.django_db
def test_대표는_기사_목록을_이름순으로_본다(owner, drivers):
    response = _client(owner).get("/api/v1/users/?group=driver")

    assert response.status_code == 200
    assert [user["name"] for user in response.json()] == ["김", "안"]


@pytest.mark.django_db
def test_권한_없으면_사용자_목록은_403(drivers):
    response = _client(drivers[0]).get("/api/v1/users/?group=driver")

    assert response.status_code == 403


def _login(username, password):
    """로그인해서 토큰을 붙인 클라이언트를 돌려준다."""
    client = APIClient()
    token = client.post("/api/v1/auth/login/", {"username": username, "password": password}).json()[
        "token"
    ]
    client.credentials(HTTP_AUTHORIZATION=f"Token {token}")
    return client


@pytest.mark.django_db
def test_비밀번호를_바꾸면_다른_기기는_로그아웃된다(django_user_model):
    django_user_model.objects.create_user(username="lee", password="old-pass1")
    phone = _login("lee", "old-pass1")
    tablet = _login("lee", "old-pass1")

    response = phone.post(
        "/api/v1/auth/password/",
        {"current_password": "old-pass1", "new_password": "new-pass22"},
    )

    assert response.status_code == 204
    assert phone.get("/api/v1/users/").status_code != 401
    assert tablet.get("/api/v1/users/").status_code == 401
    assert django_user_model.objects.get(username="lee").check_password("new-pass22")


@pytest.mark.django_db
def test_현재_비밀번호가_틀리면_400(django_user_model):
    django_user_model.objects.create_user(username="lee", password="old-pass1")
    response = _login("lee", "old-pass1").post(
        "/api/v1/auth/password/",
        {"current_password": "nope", "new_password": "new-pass22"},
    )

    assert response.status_code == 400
    assert response.json()["errors"][0] == {
        "field": "current_password",
        "code": "wrong_password",
        "message": "현재 비밀번호가 맞지 않습니다.",
    }


@pytest.mark.django_db
def test_새_비밀번호가_짧거나_숫자가_없으면_400(django_user_model):
    django_user_model.objects.create_user(username="lee", password="old-pass1")
    client = _login("lee", "old-pass1")

    for weak in ["ab1", "onlyletters"]:
        response = client.post(
            "/api/v1/auth/password/", {"current_password": "old-pass1", "new_password": weak}
        )
        assert response.status_code == 400
        assert response.json()["errors"][0]["code"] == "weak_password"
