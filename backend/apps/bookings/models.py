"""Models for Booking lifecycle, activity audit logs, assignments, and photo attachments."""
from decimal import Decimal
from django.conf import settings
from django.db import models

from apps.customers.models import Address
from apps.services.models import Service
from apps.technicians.models import TechnicianProfile
from common.models import TimeStampedModel


class BookingType(models.TextChoices):
    QUOTE_REQUIRED = "QUOTE_REQUIRED", "Price Estimate Required"
    INSPECTION_FIRST = "INSPECTION_FIRST", "Inspection First"


class BookingBusinessModel(models.TextChoices):
    MANAGED = "MANAGED", "Managed Services"
    DIRECT = "DIRECT", "Direct Marketplace"
    HYBRID = "HYBRID", "Hybrid"


class BookingSourceChannel(models.TextChoices):
    APP = "APP", "Mobile App"
    WEB = "WEB", "Customer Web"
    WHATSAPP = "WHATSAPP", "WhatsApp"
    PHONE = "PHONE", "Phone Call"
    SUPPORT_CREATED = "SUPPORT_CREATED", "Support Created"


class FulfillmentMode(models.TextChoices):
    MARKETPLACE = "MARKETPLACE", "Open Marketplace"
    MANAGED = "MANAGED", "GHARSEWA Managed"


class BookingStatus(models.TextChoices):
    REQUESTED = "REQUESTED", "Requested"
    # Direct Marketplace transitions (preserved)
    ACCEPTED = "ACCEPTED", "Accepted"
    QUOTATION_SENT = "QUOTATION_SENT", "Price Estimate Sent"
    QUOTATION_REJECTED = "QUOTATION_REJECTED", "Price Estimate Declined"
    # Managed Services lifecycle transitions
    TECHNICIAN_ASSIGNED = "TECHNICIAN_ASSIGNED", "Technician Assigned"
    TECHNICIAN_ACCEPTED = "TECHNICIAN_ACCEPTED", "Technician Accepted"
    TECHNICIAN_DECLINED = "TECHNICIAN_DECLINED", "Technician Declined"
    ESTIMATE_RECEIVED = "ESTIMATE_RECEIVED", "Price Estimate Received by Support"
    AWAITING_CUSTOMER_APPROVAL = "AWAITING_CUSTOMER_APPROVAL", "Awaiting Customer Approval"
    ESTIMATE_REJECTED = "ESTIMATE_REJECTED", "Price Estimate Declined"
    # Shared execution, inspection, payment & terminal transitions
    INSPECTION_SCHEDULED = "INSPECTION_SCHEDULED", "Inspection Scheduled"
    INSPECTION_COMPLETED = "INSPECTION_COMPLETED", "Inspection Completed"
    CONFIRMED = "CONFIRMED", "Confirmed"
    IN_PROGRESS = "IN_PROGRESS", "In Progress"
    WORK_SUBMITTED = "WORK_SUBMITTED", "Work Submitted for Review"
    WORK_REJECTED = "WORK_REJECTED", "Work Rejected / Needs Rework"
    AWAITING_PAYMENT = "AWAITING_PAYMENT", "Awaiting Payment"
    COMPLETED = "COMPLETED", "Completed"
    ON_HOLD = "ON_HOLD", "On Hold"
    REFUND_REQUIRED = "REFUND_REQUIRED", "Refund Required"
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
        null=True,
        blank=True,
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
    business_model = models.CharField(
        max_length=20,
        choices=BookingBusinessModel.choices,
        default=BookingBusinessModel.DIRECT,
        db_index=True,
    )
    source_channel = models.CharField(
        max_length=20,
        choices=BookingSourceChannel.choices,
        default=BookingSourceChannel.APP,
    )
    created_by_support = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="support_created_bookings",
    )
    assigned_support = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="support_assigned_bookings",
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
    location_landmark = models.CharField(max_length=255, blank=True, default="")
    location_accuracy_meters = models.FloatField(null=True, blank=True)
    inspection_fee = models.DecimalField(max_digits=10, decimal_places=2, default=Decimal("0.00"))
    inspection_fee_approved_at = models.DateTimeField(null=True, blank=True)
    inspection_scheduled_at = models.DateTimeField(null=True, blank=True)
    inspection_completed_at = models.DateTimeField(null=True, blank=True)
    inspection_notes = models.TextField(blank=True)
    confirmed_datetime = models.DateTimeField(null=True, blank=True)
    scheduled_appointment_at = models.DateTimeField(null=True, blank=True)
    appointment_confirmed_at = models.DateTimeField(null=True, blank=True)
    on_hold_reason = models.TextField(blank=True, default="")
    previous_status_before_hold = models.CharField(max_length=30, blank=True, default="")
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
    decision_maker = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="booking_decisions",
        help_text="Actual person (Customer, Technician, Support, Admin) who made the decision.",
    )
    recorded_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="recorded_booking_actions",
        help_text="User who entered this record into GHARSEWA.",
    )
    communication_channel = models.CharField(
        max_length=24,
        blank=True,
        default="",
        help_text="Channel through which the decision/evidence arrived (APP, WEB, WHATSAPP, PHONE, IN_PERSON, INTERNAL).",
    )
    decision_timestamp = models.DateTimeField(
        null=True,
        blank=True,
        help_text="When the original decision occurred (distinct from record creation timestamp).",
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
    provided_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="provided_booking_attachments",
        help_text="Actual Customer or Technician who provided this photo/evidence.",
    )
    source_channel = models.CharField(
        max_length=24,
        blank=True,
        default="APP",
        help_text="Channel used to provide this attachment (APP, WEB, WHATSAPP, PHONE, IN_PERSON).",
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


class AssignmentStatus(models.TextChoices):
    ASSIGNED = "ASSIGNED", "Assigned"
    ACCEPTED = "ACCEPTED", "Accepted"
    DECLINED = "DECLINED", "Declined"
    REPLACED = "REPLACED", "Replaced"


class BookingTechnicianAssignment(TimeStampedModel):
    """Immutable assignment & reassignment trail enforcing assignment-based technician access."""

    booking = models.ForeignKey(
        Booking,
        on_delete=models.CASCADE,
        related_name="technician_assignments",
    )
    technician = models.ForeignKey(
        TechnicianProfile,
        on_delete=models.PROTECT,
        related_name="job_assignments",
    )
    assigned_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        related_name="created_assignments",
    )
    status = models.CharField(
        max_length=20,
        choices=AssignmentStatus.choices,
        default=AssignmentStatus.ASSIGNED,
        db_index=True,
    )
    is_current = models.BooleanField(default=True, db_index=True)
    assignment_note = models.TextField(blank=True, default="")
    decline_reason = models.TextField(blank=True, default="")
    replacement_reason = models.TextField(blank=True, default="")
    responded_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = "booking_technician_assignments"
        ordering = ["-created_at"]
        indexes = [
            models.Index(fields=["booking", "is_current"]),
            models.Index(fields=["technician", "is_current"]),
        ]

    def __str__(self) -> str:
        return f"Assignment(Booking={self.booking_id}, Tech={self.technician_id}, {self.status})"
