"""Serializers for versioned Price Estimates / Quotations and itemized cost breakdown."""
from decimal import Decimal
from rest_framework import serializers

from apps.accounts.models import UserRole
from apps.bookings.models import BookingBusinessModel
from .models import ApprovalChannel, Quotation


class QuotationSerializer(serializers.ModelSerializer):
    """Detailed price estimate response showing transparent cost breakdown and approval metadata."""

    technician_name = serializers.SerializerMethodField()
    created_by_name = serializers.CharField(source="created_by.full_name", read_only=True, default=None)
    reviewed_by_support_name = serializers.CharField(source="reviewed_by_support.full_name", read_only=True, default=None)
    approved_by_name = serializers.CharField(source="approved_by.full_name", read_only=True, default=None)

    def get_technician_name(self, obj) -> str:
        request = self.context.get("request")
        user = getattr(request, "user", None)
        if (
            obj.booking.business_model == BookingBusinessModel.MANAGED
            and user
            and getattr(user, "is_authenticated", False)
            and user.role == UserRole.CUSTOMER
            and not user.is_staff
        ):
            return "GHARSEWA Assigned Technician"
        return obj.technician.user.full_name if obj.technician_id else "GHARSEWA Support"

    class Meta:
        model = Quotation
        fields = (
            "id",
            "booking_id",
            "technician_id",
            "technician_name",
            "created_by_name",
            "reviewed_by_support_name",
            "sent_to_customer_at",
            "approved_by_name",
            "approval_channel",
            "approval_note",
            "is_change_order",
            "terms_and_conditions",
            "version",
            "labour_cost",
            "material_cost",
            "additional_cost",
            "additional_charge_description",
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

    def to_representation(self, instance):
        data = super().to_representation(instance)
        request = self.context.get("request")
        user = getattr(request, "user", None)
        if (
            instance.booking.business_model == BookingBusinessModel.MANAGED
            and user
            and getattr(user, "is_authenticated", False)
            and user.role == UserRole.CUSTOMER
            and not user.is_staff
        ):
            data["technician_id"] = None
        return data


class QuotationItemSerializer(serializers.Serializer):
    name = serializers.CharField(max_length=160)
    description = serializers.CharField(required=False, allow_blank=True, default="")
    quantity = serializers.DecimalField(
        max_digits=10,
        decimal_places=2,
        min_value=Decimal("0.01"),
        default=Decimal("1"),
    )
    unit = serializers.CharField(max_length=32, required=False, allow_blank=True, default="")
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
    additional_charge_description = serializers.CharField(
        max_length=255,
        required=False,
        allow_blank=True,
        allow_null=True,
        default="",
    )
    items = QuotationItemSerializer(many=True, required=False, default=list)
    description = serializers.CharField(required=False, allow_blank=True, allow_null=True, default="")
    terms_and_conditions = serializers.CharField(required=False, allow_blank=True, default="")
    is_change_order = serializers.BooleanField(required=False, default=False)
    send_immediately = serializers.BooleanField(required=False, default=False)
    valid_until = serializers.DateTimeField()


class QuotationApproveSerializer(serializers.Serializer):
    approval_channel = serializers.ChoiceField(
        choices=ApprovalChannel.choices,
        required=False,
        default=ApprovalChannel.APP,
    )
    approval_note = serializers.CharField(required=False, allow_blank=True, default="")


class QuotationRejectSerializer(serializers.Serializer):
    reason = serializers.CharField(required=False, allow_blank=True, default="")
    approval_channel = serializers.ChoiceField(
        choices=ApprovalChannel.choices,
        required=False,
        default=ApprovalChannel.APP,
    )
