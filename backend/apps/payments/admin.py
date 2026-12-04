"""Django Admin registration for Payment records."""
from django.contrib import admin

from .models import Payment


@admin.register(Payment)
class PaymentAdmin(admin.ModelAdmin):
    list_display = ("booking", "amount", "currency", "payment_method", "status", "confirmed_by", "paid_at")
    list_filter = ("status", "payment_method")
    search_fields = ("booking__id", "transaction_reference", "idempotency_key")
    readonly_fields = ("id", "booking", "paid_at", "created_at", "updated_at")
