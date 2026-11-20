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
