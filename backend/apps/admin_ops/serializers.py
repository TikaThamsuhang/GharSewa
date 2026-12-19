"""Serializers for GHARSEWA Admin Portal endpoints."""
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema_field
from rest_framework import serializers

from apps.accounts.models import User
from apps.accounts.serializers import NepalPhoneField
from apps.quotations.models import Quotation
from apps.reviews.models import Review
from apps.services.models import Service, ServiceCategory
from apps.technicians.models import TechnicianProfile, TechnicianVerificationLog
from apps.technicians.serializers import (
    TechnicianServiceAreaSerializer,
    TechnicianServiceSerializer,
)
from .models import AdminAuditLog, BusinessModel, CommissionBasis, PlatformConfiguration


class AdminUserSerializer(serializers.ModelSerializer):
    full_name = serializers.CharField(read_only=True)

    class Meta:
        model = User
        fields = (
            "id",
            "phone_number",
            "email",
            "first_name",
            "last_name",
            "full_name",
            "role",
            "phone_verified",
            "is_active",
            "is_staff",
            "last_login",
            "created_at",
        )
        read_only_fields = fields


class AdminToggleUserActiveSerializer(serializers.Serializer):
    is_active = serializers.BooleanField()
    reason = serializers.CharField(required=False, allow_blank=True, default="")


class AdminTechnicianSerializer(serializers.ModelSerializer):
    phone_number = serializers.CharField(source="user.phone_number", read_only=True)
    email = serializers.EmailField(source="user.email", read_only=True)
    full_name = serializers.CharField(source="user.full_name", read_only=True)
    user_is_active = serializers.BooleanField(source="user.is_active", read_only=True)
    is_verified = serializers.BooleanField(read_only=True)
    has_id_document = serializers.SerializerMethodField()
    services = TechnicianServiceSerializer(many=True, read_only=True)
    service_areas = TechnicianServiceAreaSerializer(many=True, read_only=True)

    class Meta:
        model = TechnicianProfile
        fields = (
            "id",
            "user_id",
            "phone_number",
            "email",
            "full_name",
            "user_is_active",
            "bio",
            "years_experience",
            "verification_status",
            "verification_note",
            "is_verified",
            "id_document_type",
            "id_document_number",
            "has_id_document",
            "is_available",
            "average_rating",
            "total_reviews",
            "verified_at",
            "services",
            "service_areas",
            "created_at",
        )

    def get_has_id_document(self, obj) -> bool:
        return bool(obj.id_document)


class AdminCategorySerializer(serializers.ModelSerializer):
    services_count = serializers.IntegerField(source="services.count", read_only=True)

    class Meta:
        model = ServiceCategory
        fields = ("id", "name", "slug", "description", "display_order", "is_active", "services_count", "created_at")
        read_only_fields = ("id", "slug", "services_count", "created_at")


class AdminCategoryWriteSerializer(serializers.Serializer):
    name = serializers.CharField(max_length=120)
    description = serializers.CharField(required=False, allow_blank=True, default="")
    display_order = serializers.IntegerField(min_value=0, required=False, default=0)
    is_active = serializers.BooleanField(required=False, default=True)


class AdminServiceSerializer(serializers.ModelSerializer):
    category_id = serializers.UUIDField(source="category.id", read_only=True)
    category_name = serializers.CharField(source="category.name", read_only=True)

    class Meta:
        model = Service
        fields = ("id", "category_id", "category_name", "name", "slug", "description", "is_active", "created_at")
        read_only_fields = fields


class AdminServiceWriteSerializer(serializers.Serializer):
    category_id = serializers.PrimaryKeyRelatedField(
        queryset=ServiceCategory.objects.all(),
        source="category",
    )
    name = serializers.CharField(max_length=150)
    description = serializers.CharField(required=False, allow_blank=True, default="")
    is_active = serializers.BooleanField(required=False, default=True)


class AdminQuotationSerializer(serializers.ModelSerializer):
    technician_name = serializers.CharField(source="technician.user.full_name", read_only=True, default=None)
    customer_name = serializers.CharField(source="booking.customer.full_name", read_only=True)
    service_name = serializers.CharField(source="booking.service.name", read_only=True)
    booking_status = serializers.CharField(source="booking.status", read_only=True)

    class Meta:
        model = Quotation
        fields = (
            "id",
            "booking_id",
            "booking_status",
            "service_name",
            "customer_name",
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
        )


class AdminReviewSerializer(serializers.ModelSerializer):
    customer_name = serializers.CharField(source="customer.full_name", read_only=True)
    technician_name = serializers.CharField(source="technician.user.full_name", read_only=True)
    service_name = serializers.CharField(source="booking.service.name", read_only=True)

    class Meta:
        model = Review
        fields = (
            "id",
            "booking_id",
            "service_name",
            "customer_name",
            "technician_name",
            "rating",
            "comment",
            "is_visible",
            "created_at",
        )


class AdminToggleReviewSerializer(serializers.Serializer):
    is_visible = serializers.BooleanField()
    reason = serializers.CharField(required=False, allow_blank=True, default="")


class AdminAuditLogSerializer(serializers.ModelSerializer):
    actor_name = serializers.CharField(source="actor.full_name", read_only=True, default=None)

    class Meta:
        model = AdminAuditLog
        fields = ("id", "actor_name", "action", "target_type", "target_id", "summary", "metadata", "created_at")


class AdminVerificationLogSerializer(serializers.ModelSerializer):
    actor_name = serializers.CharField(source="actor.full_name", read_only=True, default=None)
    technician_name = serializers.CharField(source="technician.user.full_name", read_only=True)

    class Meta:
        model = TechnicianVerificationLog
        fields = (
            "id",
            "technician_id",
            "technician_name",
            "actor_name",
            "action",
            "from_status",
            "to_status",
            "reason",
            "created_at",
        )


class AdminPlatformConfigSerializer(serializers.ModelSerializer):
    updated_by_name = serializers.CharField(source="updated_by.full_name", read_only=True, default=None)
    payment_qr_url = serializers.SerializerMethodField()

    @extend_schema_field(OpenApiTypes.URI)
    def get_payment_qr_url(self, obj) -> str | None:
        if not obj.payment_qr_image:
            return None
        request = self.context.get("request")
        url = obj.payment_qr_image.url
        return request.build_absolute_uri(url) if request else url

    class Meta:
        model = PlatformConfiguration
        fields = (
            "active_business_model",
            "commission_rate_percent",
            "commission_basis",
            "payout_day_of_week",
            "support_phone",
            "support_whatsapp",
            "payment_instructions",
            "payment_qr_url",
            "updated_by_name",
            "updated_at",
        )
        read_only_fields = fields


class AdminPlatformConfigUpdateSerializer(serializers.Serializer):
    active_business_model = serializers.ChoiceField(choices=BusinessModel.choices, required=False)
    commission_rate_percent = serializers.DecimalField(
        max_digits=5,
        decimal_places=2,
        min_value=0,
        max_value=50,
        required=False,
    )
    commission_basis = serializers.ChoiceField(choices=CommissionBasis.choices, required=False)
    support_phone = serializers.CharField(max_length=24, required=False, allow_blank=True)
    support_whatsapp = serializers.CharField(max_length=24, required=False, allow_blank=True)
    payment_instructions = serializers.CharField(required=False, allow_blank=True)
    payment_qr_image = serializers.ImageField(required=False, allow_null=True)


class AdminCreateSupportUserSerializer(serializers.Serializer):
    phone_number = NepalPhoneField(max_length=20)
    password = serializers.CharField(write_only=True, min_length=8)
    first_name = serializers.CharField(max_length=100)
    last_name = serializers.CharField(max_length=100, required=False, allow_blank=True, default="")
    email = serializers.EmailField(required=False, allow_blank=True, allow_null=True, default=None)
