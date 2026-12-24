"""Serializers for payment records, online initiation/verification, and cash confirmation."""
from decimal import Decimal
from rest_framework import serializers

from .models import (
    Payment,
    PaymentAttempt,
    PaymentMethod,
    PaymentRefund,
    PayoutMethodType,
    TechnicianEarning,
    TechnicianPayout,
    TechnicianPayoutItem,
    TechnicianPayoutMethod,
)


class PaymentAttemptSerializer(serializers.ModelSerializer):
    class Meta:
        model = PaymentAttempt
        fields = (
            "id",
            "payment_method",
            "amount",
            "currency",
            "status",
            "is_demo",
            "transaction_reference",
            "failure_reason",
            "created_at",
        )
        read_only_fields = fields


class PaymentRefundSerializer(serializers.ModelSerializer):
    processed_by_name = serializers.CharField(source="processed_by.full_name", read_only=True, default=None)

    class Meta:
        model = PaymentRefund
        fields = (
            "id",
            "booking_id",
            "payment_id",
            "amount",
            "currency",
            "reason",
            "status",
            "refund_reference",
            "processed_by_name",
            "processed_at",
        )
        read_only_fields = fields


class PaymentSerializer(serializers.ModelSerializer):
    service_name = serializers.CharField(source="booking.service.name", read_only=True)
    attempts = PaymentAttemptSerializer(many=True, read_only=True)
    refunds = PaymentRefundSerializer(many=True, read_only=True)
    receipt_url = serializers.SerializerMethodField()

    class Meta:
        model = Payment
        fields = (
            "id",
            "booking_id",
            "service_name",
            "amount",
            "currency",
            "payment_method",
            "status",
            "is_demo",
            "transaction_reference",
            "failure_reason",
            "notes",
            "receipt_url",
            "paid_at",
            "attempts",
            "refunds",
            "created_at",
            "updated_at",
        )
        read_only_fields = fields

    def get_receipt_url(self, obj) -> str | None:
        if not obj.receipt_image:
            return None
        request = self.context.get("request")
        url = obj.receipt_image.url
        return request.build_absolute_uri(url) if request else url


class TechnicianPayoutMethodSerializer(serializers.ModelSerializer):
    class Meta:
        model = TechnicianPayoutMethod
        fields = (
            "id",
            "method_type",
            "account_holder_name",
            "bank_name",
            "branch_name",
            "account_number",
            "wallet_number",
            "is_default",
            "is_active",
            "updated_at",
        )
        read_only_fields = ("id", "is_active", "updated_at")

    def validate(self, attrs):
        method_type = attrs.get("method_type")
        account_num = (attrs.get("account_number") or "").strip()
        bank_name = (attrs.get("bank_name") or "").strip()
        wallet_num = (attrs.get("wallet_number") or "").strip()
        if method_type == PayoutMethodType.BANK_TRANSFER:
            if not bank_name or not account_num:
                raise serializers.ValidationError("Bank name and account number are required for bank transfers.")
        else:
            if not wallet_num:
                raise serializers.ValidationError("Wallet number is required for eSewa/Khalti payouts.")
        return attrs


class TechnicianEarningSerializer(serializers.ModelSerializer):
    service_name = serializers.CharField(source="booking.service.name", read_only=True)
    problem_name = serializers.CharField(source="booking.problem_name", read_only=True)
    technician_name = serializers.CharField(source="technician.user.full_name", read_only=True)

    class Meta:
        model = TechnicianEarning
        fields = (
            "id",
            "booking_id",
            "payment_id",
            "technician_id",
            "technician_name",
            "service_name",
            "problem_name",
            "currency",
            "gross_amount",
            "commission_eligible_amount",
            "commission_rate_percent",
            "commission_basis",
            "commission_amount",
            "net_earning",
            "status",
            "earned_date",
            "week_start_date",
            "week_end_date",
            "hold_reason",
            "reversal_reason",
            "created_at",
        )
        read_only_fields = fields


class TechnicianPayoutItemSerializer(serializers.ModelSerializer):
    earning = TechnicianEarningSerializer(read_only=True)

    class Meta:
        model = TechnicianPayoutItem
        fields = ("id", "is_active", "earning")


class TechnicianPayoutSerializer(serializers.ModelSerializer):
    technician_name = serializers.CharField(source="technician.user.full_name", read_only=True)
    technician_phone = serializers.CharField(source="technician.user.phone_number", read_only=True)
    processed_by_name = serializers.CharField(source="processed_by.full_name", read_only=True, default=None)
    items = TechnicianPayoutItemSerializer(many=True, read_only=True)

    class Meta:
        model = TechnicianPayout
        fields = (
            "id",
            "technician_id",
            "technician_name",
            "technician_phone",
            "method_snapshot",
            "period_start",
            "period_end",
            "currency",
            "gross_earnings",
            "commission_total",
            "adjustments_amount",
            "net_payable_amount",
            "status",
            "transaction_reference",
            "failure_reason",
            "notes",
            "processed_by_name",
            "processed_at",
            "paid_at",
            "items",
            "created_at",
        )
        read_only_fields = fields


class RefundPaymentSerializer(serializers.Serializer):
    reason = serializers.CharField()
    refund_reference = serializers.CharField(max_length=120, required=False, allow_blank=True, default="")


class GenerateWeeklyPayoutSerializer(serializers.Serializer):
    period_end_date = serializers.DateField(required=False, allow_null=True, default=None)
    include_current_week = serializers.BooleanField(required=False, default=False)


class MarkPayoutPaidSerializer(serializers.Serializer):
    transaction_reference = serializers.CharField(max_length=120)
    notes = serializers.CharField(required=False, allow_blank=True, default="")


class MarkPayoutFailedSerializer(serializers.Serializer):
    failure_reason = serializers.CharField()


ONLINE_PAYMENT_METHOD_CHOICES = (
    (PaymentMethod.DEMO, PaymentMethod.DEMO.label),
    (PaymentMethod.ESEWA, PaymentMethod.ESEWA.label),
    (PaymentMethod.KHALTI, PaymentMethod.KHALTI.label),
    (PaymentMethod.BANK_TRANSFER, PaymentMethod.BANK_TRANSFER.label),
)


class InitiateOnlinePaymentSerializer(serializers.Serializer):
    payment_method = serializers.ChoiceField(
        choices=ONLINE_PAYMENT_METHOD_CHOICES,
        default=PaymentMethod.DEMO,
    )
    idempotency_key = serializers.CharField(
        max_length=120,
        required=False,
        allow_blank=True,
        allow_null=True,
        default=None,
    )


class VerifyOnlinePaymentSerializer(serializers.Serializer):
    payment_method = serializers.ChoiceField(
        choices=ONLINE_PAYMENT_METHOD_CHOICES,
        default=PaymentMethod.DEMO,
    )
    transaction_reference = serializers.CharField(max_length=120)
    outcome = serializers.ChoiceField(
        choices=["SUCCESS", "FAILED", "CANCELLED"],
        required=False,
        default="SUCCESS",
    )
    amount = serializers.DecimalField(
        max_digits=12,
        decimal_places=2,
        min_value=Decimal("0.01"),
        required=False,
        allow_null=True,
        default=None,
    )
    currency = serializers.CharField(max_length=10, required=False, default="NPR")
    failure_reason = serializers.CharField(max_length=255, required=False, allow_blank=True, default="")
    idempotency_key = serializers.CharField(
        max_length=120,
        required=False,
        allow_blank=True,
        allow_null=True,
        default=None,
    )


class ConfirmCashPaymentSerializer(serializers.Serializer):
    notes = serializers.CharField(required=False, allow_blank=True, default="")
    transaction_reference = serializers.CharField(max_length=120, required=False, allow_blank=True, default="")
    idempotency_key = serializers.CharField(max_length=120, required=False, allow_blank=True, allow_null=True, default=None)


MANUAL_PAYMENT_METHOD_CHOICES = (
    (PaymentMethod.ESEWA, PaymentMethod.ESEWA.label),
    (PaymentMethod.KHALTI, PaymentMethod.KHALTI.label),
    (PaymentMethod.BANK_TRANSFER, PaymentMethod.BANK_TRANSFER.label),
    (PaymentMethod.CASH, PaymentMethod.CASH.label),
)

MANUAL_PAYMENT_CHANNEL_CHOICES = (
    ("WHATSAPP", "WhatsApp"),
    ("PHONE", "Phone"),
    ("IN_PERSON", "In Person"),
    ("APP", "App"),
    ("INTERNAL", "Internal"),
)


class ConfirmManualPaymentSerializer(serializers.Serializer):
    payment_method = serializers.ChoiceField(
        choices=MANUAL_PAYMENT_METHOD_CHOICES,
        default=PaymentMethod.BANK_TRANSFER,
    )
    channel = serializers.ChoiceField(
        choices=MANUAL_PAYMENT_CHANNEL_CHOICES,
        default="WHATSAPP",
    )
    transaction_reference = serializers.CharField(
        max_length=120,
        required=False,
        allow_blank=True,
        default="",
    )
    notes = serializers.CharField(required=False, allow_blank=True, default="")
    receipt_image = serializers.ImageField(required=False, allow_null=True, default=None)
    idempotency_key = serializers.CharField(
        max_length=120,
        required=False,
        allow_blank=True,
        allow_null=True,
        default=None,
    )

    def validate_receipt_image(self, file_obj):
        if file_obj and file_obj.size > 5 * 1024 * 1024:
            raise serializers.ValidationError("Receipt image size must not exceed 5 MB.")
        return file_obj
