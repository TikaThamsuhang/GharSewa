"""Models for platform business configuration and administrative audit logging."""
from decimal import Decimal
from django.conf import settings
from django.db import models

from common.models import TimeStampedModel


class BusinessModel(models.TextChoices):
    MANAGED = "MANAGED", "Managed Services"
    DIRECT = "DIRECT", "Direct Marketplace"
    HYBRID = "HYBRID", "Hybrid (Reserved)"


class CommissionBasis(models.TextChoices):
    FULL_AMOUNT = "FULL_AMOUNT", "Full Eligible Service Amount"
    LABOUR_ONLY = "LABOUR_ONLY", "Labour Charges Only"


class PlatformConfiguration(TimeStampedModel):
    """Backend-controlled runtime configuration for business model, commission, and support channels."""

    config_key = models.CharField(max_length=32, unique=True, default="default")
    active_business_model = models.CharField(
        max_length=20,
        choices=BusinessModel.choices,
        default=BusinessModel.MANAGED,
    )
    commission_rate_percent = models.DecimalField(
        max_digits=5,
        decimal_places=2,
        default=Decimal("5.00"),
    )
    commission_basis = models.CharField(
        max_length=24,
        choices=CommissionBasis.choices,
        default=CommissionBasis.FULL_AMOUNT,
        help_text="Configurable commission base (Full Eligible Amount vs. Labour Charges Only).",
    )
    payout_day_of_week = models.CharField(max_length=16, default="MONDAY")
    support_phone = models.CharField(max_length=24, blank=True, default="+9779810742182")
    support_whatsapp = models.CharField(max_length=24, blank=True, default="+9779810742182")
    payment_instructions = models.TextField(
        blank=True,
        default="",
        help_text="Configurable payment instructions shown in Customer App & shared by Support via WhatsApp.",
    )
    payment_qr_image = models.ImageField(
        upload_to="platform/payment_qr/",
        null=True,
        blank=True,
        help_text="Optional payment QR image shown to customers & shared by Support (Demo/Reference until live gateways).",
    )
    updated_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="platform_config_updates",
    )

    class Meta:
        db_table = "platform_configuration"

    def __str__(self) -> str:
        return f"PlatformConfiguration({self.active_business_model}, comm={self.commission_rate_percent}%)"


class AdminAuditLog(TimeStampedModel):
    """Immutable audit log of administrative actions across users, catalog, and moderation."""

    actor = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        related_name="admin_audit_logs",
    )
    action = models.CharField(max_length=60, db_index=True)
    target_type = models.CharField(max_length=40, db_index=True)
    target_id = models.CharField(max_length=64)
    summary = models.TextField()
    metadata = models.JSONField(default=dict, blank=True)

    class Meta:
        db_table = "admin_audit_logs"
        ordering = ["-created_at"]
        indexes = [
            models.Index(fields=["target_type", "created_at"]),
            models.Index(fields=["actor", "created_at"]),
        ]

    def __str__(self) -> str:
        return f"{self.action} [{self.target_type}:{self.target_id}]"
