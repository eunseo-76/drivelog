from django.contrib import admin

from .models import Customer, ItemType, Place, Process, RouteStandard, Setting, Vehicle


@admin.register(Vehicle)
class VehicleAdmin(admin.ModelAdmin):
    list_display = ["name", "model_name", "plate_no", "active"]
    list_filter = ["active"]
    search_fields = ["name", "plate_no"]


@admin.register(Customer)
class CustomerAdmin(admin.ModelAdmin):
    list_display = ["short_name", "name", "color", "active"]
    list_filter = ["active"]
    search_fields = ["name", "short_name"]


@admin.register(Place)
class PlaceAdmin(admin.ModelAdmin):
    list_display = ["short_name", "name", "is_base", "building", "default_customer", "active"]
    list_filter = ["active", "is_base"]
    search_fields = ["name", "short_name", "address"]
    filter_horizontal = ["customers"]


@admin.register(ItemType)
class ItemTypeAdmin(admin.ModelAdmin):
    list_display = ["name", "unit", "is_product", "sort_order", "active"]
    list_editable = ["sort_order"]
    list_filter = ["active"]


@admin.register(Process)
class ProcessAdmin(admin.ModelAdmin):
    list_display = ["name", "sort_order", "active"]
    list_editable = ["sort_order"]
    list_filter = ["active"]


@admin.register(RouteStandard)
class RouteStandardAdmin(admin.ModelAdmin):
    list_display = ["__str__", "std_meters", "std_minutes"]
    list_select_related = ["from_place", "to_place"]
    autocomplete_fields = ["from_place", "to_place"]
    search_fields = ["from_place__name", "to_place__name"]


@admin.register(Setting)
class SettingAdmin(admin.ModelAdmin):
    list_display = ["key", "value", "description"]
