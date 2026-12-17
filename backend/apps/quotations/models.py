"""Quotation (Price Estimate) model with itemized cost breakdown, immutable versioning, and approvals."""
from decimal import Decimal
from django.conf import settings
from django.db import models

from apps.bookings.models import Booking
from apps.technicians.models import TechnicianProfile
from common.models import TimeStampedModel


class QuotationStatus(models.TextChoices):
    DRAFT = "DRAFT", "Draft (Pending Support Review)"
    PENDING = "PENDING", "Pending Customer Response"
    APPROVED = "APPROVED", "Approved"
    REJECTED = "REJECTED", "Declined"
    EXPIRED = "EXPIRED", "Expired"


class ApprovalChannel(models.TextChoices):
    APP = "APP", "Mobile App"
    WHATSAPP = "WHATSAPP", "WhatsApp"
    PHONE = "PHONE", "Phone Call"


class Quotation(TimeStampedModel):
    """
    Itemized Price Estimate linked to a booking.

    Every revision or change order creates a new row with an incremented `version`
    so historical estimates and approvals are preserved intact.
    """

    booking = models.ForeignKey(
        Booking,
        on_delete=models.CASCADE,
        related_name="quotations",
    )
    technician = models.ForeignKey(
        TechnicianProfile,
        on_delete=models.PROTECT,
        null=True,
        blank=True,
        related_name="quotations",
    )
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="created_quotations",
    )
    reviewed_by_support = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="reviewed_quotations",
    )
    sent_to_customer_at = models.DateTimeField(null=True, blank=True)
    approved_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="approved_quotations",
    )
    approval_channel = models.CharField(
        max_length=20,
        choices=ApprovalChannel.choices,
        blank=True,
        default="",
    )
    approval_note = models.TextField(blank=True, default="")
    is_change_order = models.BooleanField(default=False)
    terms_and_conditions = models.TextField(blank=True, default="")
    version = models.PositiveIntegerField()
    labour_cost = models.DecimalField(max_digits=12, decimal_places=2, default=Decimal("0.00"))
    material_cost = models.DecimalField(max_digits=12, decimal_places=2, default=Decimal("0.00"))
    additional_cost = models.DecimalField(max_digits=12, decimal_places=2, default=Decimal("0.00"))
    total_amount = models.DecimalField(max_digits=12, decimal_places=2)
    items = models.JSONField(default=list, blank=True)
    additional_charge_description = models.CharField(max_length=255, blank=True, default="")
    description = models.TextField(blank=True, default="")
    valid_until = models.DateTimeField()
    status = models.CharField(
        max_length=20,
        choices=QuotationStatus.choices,
        default=QuotationStatus.PENDING,
        db_index=True,
    )
    rejection_reason = models.TextField(blank=True)
    customer_response_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = "quotations"
        ordering = ["-version"]
        constraints = [
            models.UniqueConstraint(
                fields=["booking", "version"],
                name="unique_quotation_version_per_booking",
            )
        ]

    def save(self, *args, **kwargs):
        self.total_amount = (
            Decimal(self.labour_cost)
            + Decimal(self.material_cost)
            + Decimal(self.additional_cost)
        )
        super().save(*args, **kwargs)

    def __str__(self) -> str:
        return f"Quotation v{self.version} for Booking({self.booking_id}) — NPR {self.total_amount}"
