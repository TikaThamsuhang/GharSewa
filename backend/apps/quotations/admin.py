"""Django Admin registration for Quotations."""
from django.contrib import admin

from .models import Quotation


@admin.register(Quotation)
class QuotationAdmin(admin.ModelAdmin):
    list_display = (
        "id",
        "booking",
        "version",
        "technician",
        "labour_cost",
        "material_cost",
        "additional_cost",
        "total_amount",
        "status",
        "valid_until",
    )
    list_filter = ("status",)
    search_fields = ("booking__id", "technician__user__phone_number", "description")
    readonly_fields = ("id", "total_amount", "customer_response_at", "created_at", "updated_at")
