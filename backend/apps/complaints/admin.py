"""Django Admin registration for Complaints."""
from django.contrib import admin

from .models import Complaint


@admin.register(Complaint)
class ComplaintAdmin(admin.ModelAdmin):
    list_display = ("subject", "booking", "submitted_by", "status", "resolved_by", "created_at")
    list_filter = ("status",)
    search_fields = ("subject", "description", "submitted_by__phone_number", "booking__id")
    readonly_fields = ("id", "booking", "submitted_by", "resolved_at", "created_at", "updated_at")
