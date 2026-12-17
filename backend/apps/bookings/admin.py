"""Django Admin registration for Bookings, activity logs, and attachments."""
from django.contrib import admin

from .models import (
    Booking,
    BookingActivityLog,
    BookingAttachment,
    BookingTechnicianAssignment,
)


class BookingActivityLogInline(admin.TabularInline):
    model = BookingActivityLog
    extra = 0
    readonly_fields = ("actor", "action", "from_status", "to_status", "note", "created_at")
    can_delete = False

    def has_add_permission(self, request, obj=None):
        return False


class BookingAttachmentInline(admin.TabularInline):
    model = BookingAttachment
    extra = 0
    readonly_fields = ("uploaded_by", "attachment_type", "file", "description", "created_at")


@admin.register(Booking)
class BookingAdmin(admin.ModelAdmin):
    list_display = (
        "id",
        "booking_type",
        "status",
        "customer",
        "technician",
        "service",
        "final_price",
        "created_at",
    )
    list_filter = ("status", "booking_type", "fulfillment_mode")
    search_fields = ("id", "customer__phone_number", "technician__user__phone_number", "description")
    readonly_fields = (
        "id",
        "created_at",
        "updated_at",
        "confirmed_datetime",
        "direct_agreement_proposed_by",
        "direct_agreement_proposed_at",
        "direct_agreement_approved_by",
        "direct_agreement_approved_at",
        "technician_completed_at",
        "customer_confirmed_at",
    )
    inlines = [BookingActivityLogInline, BookingAttachmentInline]


@admin.register(BookingTechnicianAssignment)
class BookingTechnicianAssignmentAdmin(admin.ModelAdmin):
    list_display = ("booking", "technician", "status", "is_current", "assigned_by", "created_at")
    list_filter = ("status", "is_current")
    search_fields = ("booking__id", "technician__user__phone_number")


@admin.register(BookingActivityLog)
class BookingActivityLogAdmin(admin.ModelAdmin):
    list_display = ("booking", "action", "from_status", "to_status", "actor", "created_at")
    list_filter = ("action", "to_status")
    readonly_fields = ("id", "booking", "actor", "action", "from_status", "to_status", "note", "created_at")
