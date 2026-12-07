"""Quotation model with itemized cost breakdown, immutable versioning, and expiry."""
from decimal import Decimal
from django.db import models

from apps.bookings.models import Booking
from apps.technicians.models import TechnicianProfile
from common.models import TimeStampedModel


class QuotationStatus(models.TextChoices):
    PENDING = "PENDING", "Pending Customer Response"
    APPROVED = "APPROVED", "Approved"
    REJECTED = "REJECTED", "Rejected"
    EXPIRED = "EXPIRED", "Expired"


class Quotation(TimeStampedModel):
    """
    Itemized price quotation linked to a booking.

    Every revision creates a new row with an incremented `version` so historical
    quotations are preserved intact.
    """

    booking = models.ForeignKey(
        Booking,
        on_delete=models.CASCADE,
        related_name="quotations",
    )
    technician = models.ForeignKey(
        TechnicianProfile,
        on_delete=models.PROTECT,
        related_name="quotations",
    )
    version = models.PositiveIntegerField()
    labour_cost = models.DecimalField(max_digits=12, decimal_places=2, default=Decimal("0.00"))
    material_cost = models.DecimalField(max_digits=12, decimal_places=2, default=Decimal("0.00"))
    additional_cost = models.DecimalField(max_digits=12, decimal_places=2, default=Decimal("0.00"))
    total_amount = models.DecimalField(max_digits=12, decimal_places=2)
    items = models.JSONField(default=list, blank=True)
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
