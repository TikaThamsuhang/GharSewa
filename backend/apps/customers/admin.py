"""Django Admin registration for CustomerProfile and Address."""
from django.contrib import admin

from .models import Address, CustomerProfile


@admin.register(CustomerProfile)
class CustomerProfileAdmin(admin.ModelAdmin):
    list_display = ("user", "preferred_language", "created_at")
    search_fields = ("user__phone_number", "user__first_name", "user__last_name")
    readonly_fields = ("id", "created_at", "updated_at")


@admin.register(Address)
class AddressAdmin(admin.ModelAdmin):
    list_display = ("label", "user", "city", "ward_number", "district", "is_default", "is_active")
    list_filter = ("city", "district", "is_default", "is_active")
    search_fields = ("user__phone_number", "label", "street_address")
    readonly_fields = ("id", "created_at", "updated_at")
