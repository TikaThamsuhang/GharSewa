"""Models for in-app notifications and FCM device tokens."""
from django.conf import settings
from django.db import models

from common.models import TimeStampedModel


class NotificationType(models.TextChoices):
    BOOKING_REQUESTED = "BOOKING_REQUESTED", "Booking Requested"
    BOOKING_ACCEPTED = "BOOKING_ACCEPTED", "Booking Accepted"
    BOOKING_REJECTED = "BOOKING_REJECTED", "Booking Rejected"
    INSPECTION_SCHEDULED = "INSPECTION_SCHEDULED", "Inspection Scheduled"
    INSPECTION_COMPLETED = "INSPECTION_COMPLETED", "Inspection Completed"
    QUOTATION_RECEIVED = "QUOTATION_RECEIVED", "Quotation Received"
    QUOTATION_APPROVED = "QUOTATION_APPROVED", "Quotation Approved"
    QUOTATION_REJECTED = "QUOTATION_REJECTED", "Quotation Rejected"
    DIRECT_AGREEMENT_PROPOSED = "DIRECT_AGREEMENT_PROPOSED", "Direct Agreement Proposed"
    BOOKING_CONFIRMED = "BOOKING_CONFIRMED", "Booking Confirmed"
    WORK_STARTED = "WORK_STARTED", "Work Started"
    WORK_COMPLETED = "WORK_COMPLETED", "Work Completed"
    COMPLETION_CONFIRMED = "COMPLETION_CONFIRMED", "Completion Confirmed"
    BOOKING_CANCELLED = "BOOKING_CANCELLED", "Booking Cancelled"
    BOOKING_DISPUTED = "BOOKING_DISPUTED", "Booking Disputed"
    DISPUTE_RESOLVED = "DISPUTE_RESOLVED", "Dispute Resolved"
    COMPLAINT_RESOLVED = "COMPLAINT_RESOLVED", "Complaint Resolved"
    VERIFICATION_UPDATED = "VERIFICATION_UPDATED", "Verification Updated"
    PAYMENT_CONFIRMED = "PAYMENT_CONFIRMED", "Payment Confirmed"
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
