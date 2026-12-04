"""Models for CustomerProfile and private service Addresses."""
from django.conf import settings
from django.db import models

from common.models import TimeStampedModel


class PreferredLanguage(models.TextChoices):
    ENGLISH = "en", "English"
    NEPALI = "ne", "Nepali"


class CustomerProfile(TimeStampedModel):
    """Customer-specific profile data separated from central User auth record."""

    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="customer_profile",
    )
    preferred_language = models.CharField(
        max_length=10,
        choices=PreferredLanguage.choices,
        default=PreferredLanguage.ENGLISH,
    )

    class Meta:
        db_table = "customer_profiles"

    def __str__(self) -> str:
        return f"CustomerProfile({self.user.phone_number})"


class Address(TimeStampedModel):
    """Customer service delivery address (supports Nepalese ward/tole structure)."""

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="addresses",
    )
    label = models.CharField(max_length=60, help_text="e.g. Home, Office, Rental")
    street_address = models.CharField(max_length=255, help_text="Tole, street, or nearby landmark")
    ward_number = models.PositiveSmallIntegerField(null=True, blank=True)
    city = models.CharField(max_length=100, default="Ghorahi")
    district = models.CharField(max_length=100, default="Dang")
    province = models.CharField(max_length=100, default="Lumbini")
    latitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    longitude = models.DecimalField(max_digits=9, decimal_places=6, null=True, blank=True)
    is_default = models.BooleanField(default=False)
    is_active = models.BooleanField(default=True, db_index=True)

    class Meta:
        db_table = "addresses"
        ordering = ["-is_default", "-created_at"]
        verbose_name_plural = "Addresses"
        indexes = [
            models.Index(fields=["user", "is_active"]),
        ]

    def __str__(self) -> str:
        ward = f"-{self.ward_number}" if self.ward_number else ""
        return f"{self.label}: {self.street_address}, {self.city}{ward}"
