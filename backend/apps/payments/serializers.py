"""Serializers for payment records and manual cash confirmation."""
from rest_framework import serializers

from .models import Payment


class PaymentSerializer(serializers.ModelSerializer):
    service_name = serializers.CharField(source="booking.service.name", read_only=True)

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
            "transaction_reference",
            "notes",
            "paid_at",
            "created_at",
            "updated_at",
        )
        read_only_fields = fields


class ConfirmCashPaymentSerializer(serializers.Serializer):
    notes = serializers.CharField(required=False, allow_blank=True, default="")
    transaction_reference = serializers.CharField(max_length=120, required=False, allow_blank=True, default="")
    idempotency_key = serializers.CharField(max_length=120, required=False, allow_blank=True, allow_null=True, default=None)
