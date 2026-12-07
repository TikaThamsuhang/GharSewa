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
            "items",
            "description",
            "valid_until",
            "status",
            "rejection_reason",
            "customer_response_at",
            "created_at",
            "updated_at",
        )
        read_only_fields = fields


class QuotationItemSerializer(serializers.Serializer):
    name = serializers.CharField(max_length=160)
    description = serializers.CharField(required=False, allow_blank=True, default="")
    quantity = serializers.DecimalField(
        max_digits=10,
        decimal_places=2,
        min_value=Decimal("0.01"),
        default=Decimal("1"),
    )
    unit_price = serializers.DecimalField(
        max_digits=12,
        decimal_places=2,
        min_value=Decimal("0.00"),
    )
    total = serializers.DecimalField(
        max_digits=12,
        decimal_places=2,
        min_value=Decimal("0.00"),
        required=False,
    )


class QuotationCreateSerializer(serializers.Serializer):
    labour_cost = serializers.DecimalField(
        max_digits=12,
        decimal_places=2,
        min_value=Decimal("0.00"),
        default=Decimal("0.00"),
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
    items = QuotationItemSerializer(many=True, required=False, default=list)
    description = serializers.CharField(required=False, allow_blank=True, allow_null=True, default="")
    valid_until = serializers.DateTimeField()


class QuotationRejectSerializer(serializers.Serializer):
    reason = serializers.CharField(required=False, allow_blank=True, default="")
