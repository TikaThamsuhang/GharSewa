"""Models for in-app notifications and FCM device tokens."""
from django.conf import settings
from django.db import models

from common.models import TimeStampedModel


class NotificationType(models.TextChoices):
    BOOKING_REQUESTED = "BOOKING_REQUESTED", "Booking Requested"
    TECHNICIAN_ASSIGNED = "TECHNICIAN_ASSIGNED", "Technician Assigned"
    BOOKING_ACCEPTED = "BOOKING_ACCEPTED", "Booking Accepted"
    BOOKING_REJECTED = "BOOKING_REJECTED", "Booking Rejected"
    INSPECTION_SCHEDULED = "INSPECTION_SCHEDULED", "Inspection Scheduled"
    INSPECTION_COMPLETED = "INSPECTION_COMPLETED", "Inspection Completed"
    QUOTATION_RECEIVED = "QUOTATION_RECEIVED", "Price Estimate Received"
    QUOTATION_APPROVED = "QUOTATION_APPROVED", "Price Estimate Approved"
    QUOTATION_REJECTED = "QUOTATION_REJECTED", "Price Estimate Declined"
    DIRECT_AGREEMENT_PROPOSED = "DIRECT_AGREEMENT_PROPOSED", "Direct Agreement Proposed"
    BOOKING_CONFIRMED = "BOOKING_CONFIRMED", "Booking Confirmed"
    APPOINTMENT_CONFIRMED = "APPOINTMENT_CONFIRMED", "Appointment Confirmed"
    WORK_STARTED = "WORK_STARTED", "Work Started"
    WORK_COMPLETED = "WORK_COMPLETED", "Work Completed"
    WORK_REJECTED = "WORK_REJECTED", "Work Rejected"
    COMPLETION_CONFIRMED = "COMPLETION_CONFIRMED", "Completion Confirmed"
    BOOKING_ON_HOLD = "BOOKING_ON_HOLD", "Booking Placed On Hold"
    BOOKING_CANCELLED = "BOOKING_CANCELLED", "Booking Cancelled"
    BOOKING_DISPUTED = "BOOKING_DISPUTED", "Booking Disputed"
    DISPUTE_RESOLVED = "DISPUTE_RESOLVED", "Dispute Resolved"
    COMPLAINT_RESOLVED = "COMPLAINT_RESOLVED", "Complaint Resolved"
    VERIFICATION_UPDATED = "VERIFICATION_UPDATED", "Verification Updated"
    PAYMENT_CONFIRMED = "PAYMENT_CONFIRMED", "Payment Confirmed"
    PAYMENT_FAILED = "PAYMENT_FAILED", "Payment Failed"
    PAYMENT_REFUNDED = "PAYMENT_REFUNDED", "Payment Refunded"
    EARNING_CREATED = "EARNING_CREATED", "Technician Earning Created"
    PAYOUT_PROCESSED = "PAYOUT_PROCESSED", "Weekly Payout Updated"
    SUPPORT_ALERT = "SUPPORT_ALERT", "Customer Support Alert"
    GENERAL = "GENERAL", "General"


class DevicePlatform(models.TextChoices):
    ANDROID = "ANDROID", "Android"
    IOS = "IOS", "iOS"
    WEB = "WEB", "Web"


class Notification(TimeStampedModel):
    """In-app notification stored for a user and optionally pushed via FCM."""

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="notifications",
    )
    title = models.CharField(max_length=150)
    body = models.TextField()
    notification_type = models.CharField(
        max_length=40,
        choices=NotificationType.choices,
        default=NotificationType.GENERAL,
    )
    reference_id = models.UUIDField(null=True, blank=True)
    reference_type = models.CharField(max_length=40, blank=True)
    is_read = models.BooleanField(default=False, db_index=True)
    read_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = "notifications"
        ordering = ["-created_at"]
        indexes = [
            models.Index(fields=["user", "is_read", "created_at"]),
        ]

    def __str__(self) -> str:
        return f"Notification({self.user_id}: {self.title})"


class DeviceToken(TimeStampedModel):
    """Firebase Cloud Messaging (FCM) device token associated with a user."""

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="device_tokens",
    )
    fcm_token = models.CharField(max_length=512, unique=True)
    platform = models.CharField(max_length=20, choices=DevicePlatform.choices)
    is_active = models.BooleanField(default=True)

    class Meta:
        db_table = "device_tokens"
        ordering = ["-updated_at"]
        indexes = [
            models.Index(fields=["user", "is_active"]),
        ]

    def __str__(self) -> str:
        return f"DeviceToken({self.user_id}, {self.platform})"
