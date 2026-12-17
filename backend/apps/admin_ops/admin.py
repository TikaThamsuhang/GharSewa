"""Django Admin registration for PlatformConfiguration and AdminAuditLog."""
from django.contrib import admin

from .models import AdminAuditLog, PlatformConfiguration


@admin.register(PlatformConfiguration)
class PlatformConfigurationAdmin(admin.ModelAdmin):
    list_display = ("active_business_model", "commission_rate_percent", "commission_basis", "payout_day_of_week", "updated_at")


@admin.register(AdminAuditLog)
class AdminAuditLogAdmin(admin.ModelAdmin):
    list_display = ("action", "target_type", "target_id", "actor", "created_at")
    list_filter = ("action", "target_type")
    search_fields = ("target_id", "summary", "actor__phone_number")
    readonly_fields = ("id", "actor", "action", "target_type", "target_id", "summary", "metadata", "created_at")
