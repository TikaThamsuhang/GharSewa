"""Django Admin registration for Payments, Earnings, Payouts, and Refunds."""
from django.contrib import admin

from .models import (
    Payment,
    PaymentAttempt,
    PaymentRefund,
    TechnicianEarning,
    TechnicianPayout,
    TechnicianPayoutItem,
    TechnicianPayoutMethod,
)


@admin.register(Payment)
class PaymentAdmin(admin.ModelAdmin):
    list_display = ("booking", "amount", "currency", "payment_method", "status", "is_demo", "confirmed_by", "paid_at")
    list_filter = ("status", "payment_method", "is_demo")
    search_fields = ("booking__id", "transaction_reference", "idempotency_key")
    readonly_fields = ("id", "booking", "paid_at", "created_at", "updated_at")


@admin.register(PaymentAttempt)
class PaymentAttemptAdmin(admin.ModelAdmin):
    list_display = ("booking", "payment_method", "amount", "currency", "status", "is_demo", "transaction_reference", "created_at")
    list_filter = ("status", "payment_method", "is_demo")
    search_fields = ("booking__id", "transaction_reference")
    readonly_fields = ("id", "booking", "payment", "created_at", "updated_at")


@admin.register(PaymentRefund)
class PaymentRefundAdmin(admin.ModelAdmin):
    list_display = ("booking", "amount", "currency", "status", "refund_reference", "processed_by", "processed_at")


@admin.register(TechnicianPayoutMethod)
class TechnicianPayoutMethodAdmin(admin.ModelAdmin):
    list_display = ("technician", "method_type", "account_holder_name", "bank_name", "is_default", "is_active")


@admin.register(TechnicianEarning)
class TechnicianEarningAdmin(admin.ModelAdmin):
    list_display = ("technician", "booking", "gross_amount", "commission_amount", "net_earning", "status", "week_start_date", "week_end_date")
    list_filter = ("status", "commission_basis", "week_start_date")


@admin.register(TechnicianPayout)
class TechnicianPayoutAdmin(admin.ModelAdmin):
    list_display = ("technician", "period_start", "period_end", "net_payable_amount", "status", "transaction_reference", "paid_at")
    list_filter = ("status", "period_end")


@admin.register(TechnicianPayoutItem)
class TechnicianPayoutItemAdmin(admin.ModelAdmin):
    list_display = ("payout", "earning", "is_active")
