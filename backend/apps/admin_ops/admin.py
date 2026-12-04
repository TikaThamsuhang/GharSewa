"""Django Admin registration for AdminAuditLog."""
from django.contrib import admin

from .models import AdminAuditLog


@admin.register(AdminAuditLog)
class AdminAuditLogAdmin(admin.ModelAdmin):
    list_display = ("action", "target_type", "target_id", "actor", "created_at")
    list_filter = ("action", "target_type")
    search_fields = ("target_id", "summary", "actor__phone_number")
    readonly_fields = ("id", "actor", "action", "target_type", "target_id", "summary", "metadata", "created_at")
