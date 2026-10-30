from django.contrib import admin
from django.core.exceptions import ValidationError
from django.forms.models import BaseInlineFormSet
from simple_history.admin import SimpleHistoryAdmin

from .models import (
    Customer,
    CustomerPlace,
    ItemType,
    Place,
    Process,
    RouteStandard,
    Setting,
    Vehicle,
)


@admin.register(Vehicle)
class VehicleAdmin(SimpleHistoryAdmin):
    list_display = ["name", "model_name", "plate_no", "active"]
    list_filter = ["active"]
    search_fields = ["name", "plate_no"]


@admin.register(Customer)
class CustomerAdmin(SimpleHistoryAdmin):
    list_display = ["short_name", "name", "color", "active"]
    list_filter = ["active"]
    search_fields = ["name", "short_name"]


class CustomerPlaceFormSet(BaseInlineFormSet):
    """한 번에 저장하는 연결 고객사 중 '기본'이 둘 이상이면 막는다."""

    def clean(self):
        super().clean()
        defaults = [
            form
            for form in self.forms
            if form.cleaned_data.get("is_default") and not form.cleaned_data.get("DELETE")
        ]
        if len(defaults) > 1:
            raise ValidationError("기본 고객사는 하나만 고를 수 있습니다.")


class CustomerPlaceInline(admin.TabularInline):
    model = CustomerPlace
    formset = CustomerPlaceFormSet
    extra = 0


@admin.register(Place)
class PlaceAdmin(SimpleHistoryAdmin):
    list_display = ["short_name", "name", "is_base", "building", "active"]
    list_filter = ["active", "is_base"]
    search_fields = ["name", "short_name", "address"]
    inlines = [CustomerPlaceInline]


@admin.register(ItemType)
class ItemTypeAdmin(SimpleHistoryAdmin):
    list_display = ["name", "unit", "is_product", "sort_order", "active"]
    list_editable = ["sort_order"]
    list_filter = ["active"]


@admin.register(Process)
class ProcessAdmin(SimpleHistoryAdmin):
    list_display = ["name", "sort_order", "active"]
    list_editable = ["sort_order"]
    list_filter = ["active"]


@admin.register(RouteStandard)
class RouteStandardAdmin(SimpleHistoryAdmin):
    list_display = ["__str__", "std_meters", "std_minutes"]
    list_select_related = ["from_place", "to_place"]
    autocomplete_fields = ["from_place", "to_place"]
    search_fields = ["from_place__name", "to_place__name"]


@admin.register(Setting)
class SettingAdmin(SimpleHistoryAdmin):
    list_display = ["key", "value", "description"]
