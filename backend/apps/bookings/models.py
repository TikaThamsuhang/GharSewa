"""Models for Booking lifecycle, activity audit logs, and photo attachments."""
from django.conf import settings
from django.db import models

from apps.customers.models import Address
from apps.services.models import Service
from apps.technicians.models import TechnicianProfile
from common.models import TimeStampedModel


class BookingType(models.TextChoices):
    QUOTE_REQUIRED = "QUOTE_REQUIRED", "Quote Required"
    INSPECTION_FIRST = "INSPECTION_FIRST", "Inspection First"


class FulfillmentMode(models.TextChoices):
    MARKETPLACE = "MARKETPLACE", "Open Marketplace"
    MANAGED = "MANAGED", "GHARSEWA Managed"


class BookingStatus(models.TextChoices):
    REQUESTED = "REQUESTED", "Requested"
    ACCEPTED = "ACCEPTED", "Accepted"
    INSPECTION_SCHEDULED = "INSPECTION_SCHEDULED", "Inspection Scheduled"
    INSPECTION_COMPLETED = "INSPECTION_COMPLETED", "Inspection Completed"
    QUOTATION_SENT = "QUOTATION_SENT", "Quotation Sent"
    QUOTATION_REJECTED = "QUOTATION_REJECTED", "Quotation Rejected"
    CONFIRMED = "CONFIRMED", "Confirmed"
    IN_PROGRESS = "IN_PROGRESS", "In Progress"
    COMPLETED = "COMPLETED", "Completed"
    REJECTED = "REJECTED", "Rejected"
    CANCELLED = "CANCELLED", "Cancelled"
    DISPUTED = "DISPUTED", "Disputed"


class AttachmentType(models.TextChoices):
    CUSTOMER_PHOTO = "CUSTOMER_PHOTO", "Customer Problem Photo"
    BEFORE_PHOTO = "BEFORE_PHOTO", "Before Work Photo"
    AFTER_PHOTO = "AFTER_PHOTO", "After Work Photo"


class UrgencyLevel(models.TextChoices):
    LOW = "LOW", "Low"
    NORMAL = "NORMAL", "Normal"
    HIGH = "HIGH", "High"
    URGENT = "URGENT", "Urgent"


class Booking(TimeStampedModel):
    """
    Core service booking connecting a customer, verified technician, service, and address.

    Supports both QUOTE_REQUIRED and INSPECTION_FIRST workflows, including
    post-inspection direct price agreements and future GHARSEWA-managed fulfillment.
    """

    customer = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="customer_bookings",
    )
    technician = models.ForeignKey(
        TechnicianProfile,
        on_delete=models.PROTECT,
        related_name="bookings",
    )
    service = models.ForeignKey(
        Service,
        on_delete=models.PROTECT,
        related_name="bookings",
    )
    address = models.ForeignKey(
        Address,
        on_delete=models.PROTECT,
        related_name="bookings",
    )
    booking_type = models.CharField(
        max_length=30,
        choices=BookingType.choices,
        default=BookingType.QUOTE_REQUIRED,
    )
    fulfillment_mode = models.CharField(
        max_length=20,
        choices=FulfillmentMode.choices,
        default=FulfillmentMode.MARKETPLACE,
    )
    status = models.CharField(
        max_length=30,
        choices=BookingStatus.choices,
        default=BookingStatus.REQUESTED,
        db_index=True,
    )
    problem_name = models.CharField(max_length=160, blank=True, default="")
    description = models.TextField(blank=True, default="")
    customer_notes = models.TextField(blank=True, default="")
    urgency = models.CharField(
        max_length=16,
        choices=UrgencyLevel.choices,
        default=UrgencyLevel.NORMAL,
    )
    preferred_datetime = models.DateTimeField(null=True, blank=True)
    service_latitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    service_longitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    inspection_scheduled_at = models.DateTimeField(null=True, blank=True)
    inspection_completed_at = models.DateTimeField(null=True, blank=True)
    inspection_notes = models.TextField(blank=True)
    confirmed_datetime = models.DateTimeField(null=True, blank=True)
    expires_at = models.DateTimeField(
        null=True,
        blank=True,
        help_text="Optional future auto-expiry timestamp.",
    )

    # Direct agreement fields (INSPECTION_FIRST after INSPECTION_COMPLETED)
    direct_agreed_price = models.DecimalField(
        max_digits=12,
        decimal_places=2,
        null=True,
        blank=True,
    )
    direct_agreement_description = models.TextField(blank=True)
    direct_agreement_proposed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="proposed_direct_agreements",
    )
    direct_agreement_proposed_at = models.DateTimeField(null=True, blank=True)
    direct_agreement_approved_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="approved_direct_agreements",
    )
    direct_agreement_approved_at = models.DateTimeField(null=True, blank=True)

    # Financial & completion sign-off
    final_price = models.DecimalField(
        max_digits=12,
        decimal_places=2,
        null=True,
        blank=True,
    )
    technician_completed_at = models.DateTimeField(null=True, blank=True)
    customer_confirmed_at = models.DateTimeField(null=True, blank=True)

    # Rejection, cancellation, and dispute resolution
    rejection_reason = models.TextField(blank=True)
    cancellation_reason = models.TextField(blank=True)
    cancelled_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="cancelled_bookings",
    )
    dispute_reason = models.TextField(blank=True)
    resolution_note = models.TextField(blank=True)
    resolved_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="resolved_disputes",
    )

    class Meta:
        db_table = "bookings"
        ordering = ["-created_at"]
        indexes = [
            models.Index(fields=["customer", "status", "created_at"]),
            models.Index(fields=["technician", "status", "created_at"]),
        ]

    def __str__(self) -> str:
        return f"Booking({self.id}) [{self.booking_type} | {self.status}]"


class BookingActivityLog(TimeStampedModel):
    """Immutable audit trail for booking transitions, quotes, agreements, and disputes."""

    booking = models.ForeignKey(
        Booking,
        on_delete=models.CASCADE,
        related_name="activity_logs",
    )
    actor = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        related_name="booking_actions",
    )
    action = models.CharField(max_length=50)
    from_status = models.CharField(max_length=30, blank=True)
    to_status = models.CharField(max_length=30, blank=True)
    note = models.TextField(blank=True)

    class Meta:
        db_table = "booking_activity_logs"
        ordering = ["created_at"]
        indexes = [
            models.Index(fields=["booking", "created_at"]),
        ]

    def __str__(self) -> str:
        return f"{self.booking_id}: {self.action} ({self.from_status} -> {self.to_status})"


class BookingAttachment(TimeStampedModel):
    """Customer problem photos and technician before/after work photos."""

    booking = models.ForeignKey(
        Booking,
        on_delete=models.CASCADE,
        related_name="attachments",
    )
    uploaded_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        related_name="booking_attachments",
    )
    file = models.ImageField(upload_to="bookings/attachments/")
    attachment_type = models.CharField(
        max_length=20,
        choices=AttachmentType.choices,
    )
    description = models.CharField(max_length=255, blank=True)

    class Meta:
        db_table = "booking_attachments"
        ordering = ["created_at"]
