from django.contrib import admin
from django.urls import include, path
from knox.views import LogoutAllView, LogoutView
from rest_framework.routers import DefaultRouter

from accounts.views import LoginView, PasswordChangeView, UserViewSet
from logbook.views import (
    CargoEventViewSet,
    CargoViewSet,
    CustomerAnalysisView,
    CustomerDetailView,
    DriverAnalysisView,
    DriverDetailView,
    RunViewSet,
    ShiftViewSet,
    StatusView,
    StopViewSet,
    VehicleAnalysisView,
    VehicleDetailView,
)
from masters.views import (
    CustomerViewSet,
    ItemTypeViewSet,
    PlaceViewSet,
    ProcessViewSet,
    SettingViewSet,
    VehicleViewSet,
)

router = DefaultRouter()
router.register("users", UserViewSet)
router.register("customers", CustomerViewSet)
router.register("vehicles", VehicleViewSet)
router.register("item-types", ItemTypeViewSet)
router.register("processes", ProcessViewSet)
router.register("settings", SettingViewSet)
router.register("places", PlaceViewSet)
router.register("shifts", ShiftViewSet, basename="shift")
router.register("stops", StopViewSet, basename="stop")
router.register("runs", RunViewSet, basename="run")
router.register("cargos", CargoViewSet, basename="cargo")
router.register("cargo-events", CargoEventViewSet, basename="cargo-event")

urlpatterns = [
    path("admin/", admin.site.urls),
    path("api/v1/auth/login/", LoginView.as_view()),
    path("api/v1/auth/logout/", LogoutView.as_view()),
    path("api/v1/auth/logout-all/", LogoutAllView.as_view()),
    path("api/v1/auth/password/", PasswordChangeView.as_view()),
    path("api/v1/status/", StatusView.as_view()),
    path("api/v1/analysis/customers/", CustomerAnalysisView.as_view()),
    path("api/v1/analysis/customers/<uuid:pk>/", CustomerDetailView.as_view()),
    path("api/v1/analysis/drivers/", DriverAnalysisView.as_view()),
    path("api/v1/analysis/drivers/<uuid:pk>/", DriverDetailView.as_view()),
    path("api/v1/analysis/vehicles/", VehicleAnalysisView.as_view()),
    path("api/v1/analysis/vehicles/<uuid:pk>/", VehicleDetailView.as_view()),
    path("api/v1/", include(router.urls)),
]
