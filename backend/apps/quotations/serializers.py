"""Serializers for versioned Quotations and itemized cost breakdown."""
from decimal import Decimal
from rest_framework import serializers

from .models import Quotation


class QuotationSerializer(serializers.ModelSerializer):
    """Detailed quotation response showing transparent cost breakdown and expiry."""

    technician_name = serializers.CharField(source="technician.user.full_name", read_only=True)

    class Meta:
        model = Quotation
        fields = (
            "id",
            "booking_id",
            "technician_id",
            "technician_name",
            "version",
            "labour_cost",
            "material_cost",
            "additional_cost",
            "total_amount",
            "description",
            "valid_until",
            "status",
            "rejection_reason",
            "customer_response_at",
            "created_at",
            "updated_at",
        )
        read_only_fields = fields


class QuotationCreateSerializer(serializers.Serializer):
    labour_cost = serializers.DecimalField(
        max_digits=12,
        decimal_places=2,
        min_value=Decimal("0.00"),
    )
    material_cost = serializers.DecimalField(
        max_digits=12,
        decimal_places=2,
        min_value=Decimal("0.00"),
        default=Decimal("0.00"),
    )
    additional_cost = serializers.DecimalField(
        max_digits=12,
        decimal_places=2,
        min_value=Decimal("0.00"),
        default=Decimal("0.00"),
    )
    description = serializers.CharField()
    valid_until = serializers.DateTimeField()


class QuotationRejectSerializer(serializers.Serializer):
    reason = serializers.CharField(required=False, allow_blank=True, default="")
