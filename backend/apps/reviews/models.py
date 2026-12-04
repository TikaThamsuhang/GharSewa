"""Review model for customer ratings on completed bookings."""
from django.conf import settings
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models

from apps.bookings.models import Booking
from apps.technicians.models import TechnicianProfile
from common.models import TimeStampedModel


class Review(TimeStampedModel):
    """Customer rating (1-5) and feedback for a completed booking."""

    booking = models.OneToOneField(
        Booking,
        on_delete=models.CASCADE,
        related_name="review",
    )
    customer = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.PROTECT,
        related_name="reviews_given",
    )
    technician = models.ForeignKey(
        TechnicianProfile,
        on_delete=models.PROTECT,
        related_name="reviews",
    )
    rating = models.PositiveSmallIntegerField(
        validators=[MinValueValidator(1), MaxValueValidator(5)]
    )
    comment = models.TextField(blank=True)
    is_visible = models.BooleanField(default=True, db_index=True)

    class Meta:
        db_table = "reviews"
        ordering = ["-created_at"]

    def __str__(self) -> str:
        return f"Review({self.rating}/5 for Technician {self.technician_id})"
