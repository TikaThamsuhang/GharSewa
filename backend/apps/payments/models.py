"""Models for customer payments, verification attempts, refunds, technician earnings, and weekly payouts."""
from decimal import Decimal
from django.conf import settings
from django.db import models
from django.db.models import Q

from apps.bookings.models import Booking
from apps.technicians.models import TechnicianProfile
from common.models import TimeStampedModel


class PaymentMethod(models.TextChoices):
    DEMO = "DEMO", "Demo Payment"
    CASH = "CASH", "Cash"
    ESEWA = "ESEWA", "eSewa"
    KHALTI = "KHALTI", "Khalti"
    BANK_TRANSFER = "BANK_TRANSFER", "Bank Transfer"


class PaymentStatus(models.TextChoices):
    PENDING = "PENDING", "Pending"
    PROCESSING = "PROCESSING", "Processing"
    PAID = "PAID", "Paid"
    FAILED = "FAILED", "Failed"
    CANCELLED = "CANCELLED", "Cancelled"
    REFUNDED = "REFUNDED", "Refunded"


class PayoutMethodType(models.TextChoices):
    BANK_TRANSFER = "BANK_TRANSFER", "Bank Transfer"
    ESEWA = "ESEWA", "eSewa Wallet"
    KHALTI = "KHALTI", "Khalti Wallet"


class EarningStatus(models.TextChoices):
    PENDING = "PENDING", "Pending"
    AVAILABLE = "AVAILABLE", "Available for Payout"
    INCLUDED_IN_PAYOUT = "INCLUDED_IN_PAYOUT", "Included in Weekly Payout"
    PAID = "PAID", "Paid Out"
    ON_HOLD = "ON_HOLD", "On Hold"
    REVERSED = "REVERSED", "Reversed / Refunded"


class PayoutStatus(models.TextChoices):
    PENDING = "PENDING", "Pending"
    PROCESSING = "PROCESSING", "Processing"
    PAID = "PAID", "Paid"
    FAILED = "FAILED", "Failed"


class Payment(TimeStampedModel):
    """Payment record linked 1-to-1 with a confirmed/completed booking (Money received by GHARSEWA)."""

    booking = models.OneToOneField(
        Booking,
        on_delete=models.PROTECT,
        related_name="payment",
    )
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    currency = models.CharField(max_length=10, default="NPR")
    payment_method = models.CharField(
        max_length=20,
        choices=PaymentMethod.choices,
        default=PaymentMethod.DEMO,
    )
    status = models.CharField(
        max_length=20,
        choices=PaymentStatus.choices,
        default=PaymentStatus.PENDING,
        db_index=True,
    )
    is_demo = models.BooleanField(default=False)
    transaction_reference = models.CharField(max_length=120, blank=True)
    provider_reference = models.CharField(max_length=120, blank=True, default="")
    failure_reason = models.CharField(max_length=255, blank=True, default="")
    provider_payload = models.JSONField(default=dict, blank=True)
    idempotency_key = models.CharField(
        max_length=120,
        unique=True,
        null=True,
        blank=True,
        help_text="Prevents duplicate payment confirmation or callback processing.",
    )
    notes = models.TextField(blank=True)
    receipt_image = models.ImageField(
        upload_to="payments/receipts/",
        null=True,
        blank=True,
        help_text="Optional payment screenshot/receipt uploaded when Support confirms a manual payment.",
    )
    confirmed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="confirmed_payments",
    )
    paid_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = "payments"
        ordering = ["-created_at"]

    def __str__(self) -> str:
        return f"Payment(NPR {self.amount} - {self.status} for Booking {self.booking_id})"


class PaymentAttempt(TimeStampedModel):
    """Immutable audit trail of initiated, failed, cancelled, and verified payment attempts."""

    booking = models.ForeignKey(
        Booking,
        on_delete=models.CASCADE,
        related_name="payment_attempts",
    )
    payment = models.ForeignKey(
        Payment,
        on_delete=models.CASCADE,
        related_name="attempts",
    )
    payment_method = models.CharField(max_length=20, choices=PaymentMethod.choices)
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    currency = models.CharField(max_length=10, default="NPR")
    status = models.CharField(max_length=20, choices=PaymentStatus.choices)
    is_demo = models.BooleanField(default=False)
    transaction_reference = models.CharField(max_length=120, blank=True, default="")
    provider_reference = models.CharField(max_length=120, blank=True, default="")
    idempotency_key = models.CharField(max_length=120, blank=True, default="")
    failure_reason = models.CharField(max_length=255, blank=True, default="")
    provider_payload = models.JSONField(default=dict, blank=True)

    class Meta:
        db_table = "payment_attempts"
        ordering = ["-created_at"]

    def __str__(self) -> str:
        return f"PaymentAttempt({self.transaction_reference} - {self.status})"


class PaymentRefund(TimeStampedModel):
    """Explicit record for customer payment refunds and booking reversals."""

    booking = models.ForeignKey(
        Booking,
        on_delete=models.PROTECT,
        related_name="refunds",
    )
    payment = models.ForeignKey(
        Payment,
        on_delete=models.PROTECT,
        related_name="refunds",
    )
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    currency = models.CharField(max_length=10, default="NPR")
    reason = models.TextField()
    status = models.CharField(max_length=20, default="PROCESSED")
    refund_reference = models.CharField(max_length=120, blank=True, default="")
    processed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        related_name="processed_refunds",
    )
    processed_at = models.DateTimeField()

    class Meta:
        db_table = "payment_refunds"
        ordering = ["-created_at"]


class TechnicianPayoutMethod(TimeStampedModel):
    """Stores technician bank transfer or digital wallet payout details."""

    technician = models.ForeignKey(
        TechnicianProfile,
        on_delete=models.CASCADE,
        related_name="payout_methods",
    )
    method_type = models.CharField(max_length=20, choices=PayoutMethodType.choices)
    account_holder_name = models.CharField(max_length=120)
    bank_name = models.CharField(max_length=120, blank=True, default="")
    branch_name = models.CharField(max_length=120, blank=True, default="")
    account_number = models.CharField(max_length=80, blank=True, default="")
    wallet_number = models.CharField(max_length=40, blank=True, default="")
    is_default = models.BooleanField(default=True)
    is_active = models.BooleanField(default=True)

    class Meta:
        db_table = "technician_payout_methods"
        ordering = ["-is_default", "-updated_at"]

    def masked_summary(self) -> dict:
        identifier = self.account_number or self.wallet_number
        masked = f"****{identifier[-4:]}" if len(identifier) > 4 else identifier
        return {
            "method_type": self.method_type,
            "account_holder_name": self.account_holder_name,
            "bank_name": self.bank_name,
            "branch_name": self.branch_name,
            "account_or_wallet_masked": masked,
        }

    def full_details(self) -> dict:
        return {
            "method_type": self.method_type,
            "account_holder_name": self.account_holder_name,
            "bank_name": self.bank_name,
            "branch_name": self.branch_name,
            "account_number": self.account_number,
            "wallet_number": self.wallet_number,
        }


class TechnicianEarning(TimeStampedModel):
    """
    Immutable technician earning & 5% commission snapshot per verified paid booking.

    Linked 1-to-1 with Payment and Booking to prevent duplicate earnings.
    """

    booking = models.OneToOneField(
        Booking,
        on_delete=models.PROTECT,
        related_name="technician_earning",
    )
    payment = models.OneToOneField(
        Payment,
        on_delete=models.PROTECT,
        related_name="technician_earning",
    )
    technician = models.ForeignKey(
        TechnicianProfile,
        on_delete=models.PROTECT,
        related_name="earnings",
    )
    currency = models.CharField(max_length=10, default="NPR")
    gross_amount = models.DecimalField(max_digits=12, decimal_places=2)
    commission_eligible_amount = models.DecimalField(max_digits=12, decimal_places=2)
    commission_rate_percent = models.DecimalField(
        max_digits=5, decimal_places=2, default=Decimal("5.00")
    )
    commission_basis = models.CharField(max_length=24, default="FULL_AMOUNT")
    commission_amount = models.DecimalField(max_digits=12, decimal_places=2)
    net_earning = models.DecimalField(max_digits=12, decimal_places=2)
    status = models.CharField(
        max_length=24,
        choices=EarningStatus.choices,
        default=EarningStatus.AVAILABLE,
        db_index=True,
    )
    earned_date = models.DateField(db_index=True)
    week_start_date = models.DateField(db_index=True)
    week_end_date = models.DateField(db_index=True)
    hold_reason = models.TextField(blank=True, default="")
    reversal_reason = models.TextField(blank=True, default="")

    class Meta:
        db_table = "technician_earnings"
        ordering = ["-earned_date", "-created_at"]
        indexes = [
            models.Index(fields=["technician", "status", "week_start_date"]),
        ]

    def __str__(self) -> str:
        return f"Earning(Tech={self.technician_id}, Net NPR {self.net_earning}, {self.status})"


class TechnicianPayout(TimeStampedModel):
    """Weekly Monday payout batch for one technician covering a Monday–Sunday period."""

    technician = models.ForeignKey(
        TechnicianProfile,
        on_delete=models.PROTECT,
        related_name="payouts",
    )
    payout_method = models.ForeignKey(
        TechnicianPayoutMethod,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="payouts",
    )
    method_snapshot = models.JSONField(default=dict, blank=True)
    period_start = models.DateField()
    period_end = models.DateField()
    currency = models.CharField(max_length=10, default="NPR")
    gross_earnings = models.DecimalField(max_digits=12, decimal_places=2)
    commission_total = models.DecimalField(max_digits=12, decimal_places=2)
    adjustments_amount = models.DecimalField(
        max_digits=12, decimal_places=2, default=Decimal("0.00")
    )
    net_payable_amount = models.DecimalField(max_digits=12, decimal_places=2)
    status = models.CharField(
        max_length=20,
        choices=PayoutStatus.choices,
        default=PayoutStatus.PENDING,
        db_index=True,
    )
    transaction_reference = models.CharField(max_length=120, blank=True, default="")
    failure_reason = models.TextField(blank=True, default="")
    notes = models.TextField(blank=True, default="")
    processed_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="processed_payouts",
    )
    processed_at = models.DateTimeField(null=True, blank=True)
    paid_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        db_table = "technician_payouts"
        ordering = ["-period_end", "-created_at"]
        indexes = [
            models.Index(fields=["technician", "status"]),
            models.Index(fields=["period_start", "period_end"]),
        ]

    def __str__(self) -> str:
        return f"Payout({self.technician_id}, {self.period_start}..{self.period_end}, {self.status})"


class TechnicianPayoutItem(TimeStampedModel):
    """Links individual earning records to a weekly TechnicianPayout batch safely."""

    payout = models.ForeignKey(
        TechnicianPayout,
        on_delete=models.CASCADE,
        related_name="items",
    )
    earning = models.ForeignKey(
        TechnicianEarning,
        on_delete=models.PROTECT,
        related_name="payout_items",
    )
    is_active = models.BooleanField(default=True, db_index=True)

    class Meta:
        db_table = "technician_payout_items"
        constraints = [
            models.UniqueConstraint(
                fields=["earning"],
                condition=Q(is_active=True),
                name="unique_active_payout_item_per_earning",
            )
        ]
