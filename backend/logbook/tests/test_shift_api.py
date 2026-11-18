import pytest
from rest_framework.test import APIClient

from logbook.tests.conftest import at


@pytest.fixture
def api(driver):
    client = APIClient()
    client.force_authenticate(driver)
    return client


@pytest.mark.django_db
def test_진행_중인_근무만_돌려준다(api, make_shift):
    make_shift(at(8), at(19))
    open_shift = make_shift(at(20))

    response = api.get("/api/v1/shifts/?open=true")

    assert response.status_code == 200
    assert [item["id"] for item in response.json()] == [str(open_shift.id)]


@pytest.mark.django_db
def test_진행_중인_근무가_없으면_빈_목록(api, make_shift):
    make_shift(at(8), at(19))

    response = api.get("/api/v1/shifts/?open=true")

    assert response.json() == []
