from django.contrib import admin
from django.urls import include, path
from rest_framework.routers import DefaultRouter

from masters.views import (
    CustomerViewSet,
    ItemtypeViewSet,
    PlaceViewSet,
    ProcessViewSet,
    SettingViewSet,
    VehicleViewSet,
)

router = DefaultRouter()
router.register("customers", CustomerViewSet)
router.register("vehicle", VehicleViewSet)
router.register("itemtype", ItemtypeViewSet)
router.register("process", ProcessViewSet)
router.register("setting", SettingViewSet)
router.register("places", PlaceViewSet)

urlpatterns = [
    path("admin/", admin.site.urls),
    path("api/v1/", include(router.urls)),
]
