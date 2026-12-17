"""Serializers for technician profiles, verification, services, areas, and public search."""
from drf_spectacular.utils import extend_schema_field
from rest_framework import serializers

from apps.services.models import Service
from .models import (
    IDDocumentType,
    TechnicianProfile,
    TechnicianService,
    TechnicianServiceArea,
    TechnicianUnavailablePeriod,
    TechnicianVerificationLog,
    TechnicianVerificationStatus,
    TechnicianWorkingSchedule,
)


class TechnicianServiceSerializer(serializers.ModelSerializer):
    service_id = serializers.PrimaryKeyRelatedField(
        queryset=Service.objects.filter(is_active=True, category__is_active=True),
        source="service",
    )
    service_name = serializers.CharField(source="service.name", read_only=True)
    category_name = serializers.CharField(source="service.category.name", read_only=True)
    category_slug = serializers.CharField(source="service.category.slug", read_only=True)

    class Meta:
        model = TechnicianService
        fields = (
            "id",
            "service_id",
            "service_name",
            "category_name",
            "category_slug",
            "description",
            "min_price",
            "max_price",
            "is_active",
        )
        read_only_fields = ("id", "service_name", "category_name", "category_slug")


class TechnicianServiceUpdateSerializer(serializers.ModelSerializer):
    class Meta:
        model = TechnicianService
        fields = ("description", "min_price", "max_price", "is_active")

    def validate(self, attrs):
        min_p = attrs.get("min_price", self.instance.min_price if self.instance else None)
        max_p = attrs.get("max_price", self.instance.max_price if self.instance else None)
        if min_p is not None and max_p is not None and min_p > max_p:
            raise serializers.ValidationError({"min_price": "Minimum price cannot exceed maximum price."})
        return attrs


class TechnicianServiceAreaSerializer(serializers.ModelSerializer):
    class Meta:
        model = TechnicianServiceArea
        fields = ("id", "city", "district", "ward_number", "is_active")
        read_only_fields = ("id",)


class TechnicianWorkingScheduleSerializer(serializers.ModelSerializer):
    day_name = serializers.CharField(source="get_day_of_week_display", read_only=True)

    class Meta:
        model = TechnicianWorkingSchedule
        fields = ("id", "day_of_week", "day_name", "is_working", "start_time", "end_time")
        read_only_fields = ("id", "day_name")

    def validate(self, attrs):
        is_working = attrs.get("is_working", True)
        start_time = attrs.get("start_time")
        end_time = attrs.get("end_time")
        if is_working and start_time and end_time and start_time >= end_time:
            raise serializers.ValidationError({"end_time": "End time must be after start time."})
        return attrs


class TechnicianUnavailablePeriodSerializer(serializers.ModelSerializer):
    class Meta:
        model = TechnicianUnavailablePeriod
        fields = ("id", "start_datetime", "end_datetime", "reason", "created_at")
        read_only_fields = ("id", "created_at")

    def validate(self, attrs):
        start_dt = attrs.get("start_datetime")
        end_dt = attrs.get("end_datetime")
        if start_dt and end_dt and end_dt <= start_dt:
            raise serializers.ValidationError({"end_datetime": "End time must be after start time."})
        return attrs


class TechnicianVerificationUploadSerializer(serializers.Serializer):
    id_document = serializers.FileField()
    id_document_type = serializers.ChoiceField(choices=IDDocumentType.choices)
    id_document_number = serializers.CharField(max_length=60, required=False, allow_blank=True, default="")


class AdminVerificationDecisionSerializer(serializers.Serializer):
    status = serializers.ChoiceField(
        choices=[
            (TechnicianVerificationStatus.VERIFIED, "Verified"),
            (TechnicianVerificationStatus.REJECTED, "Rejected"),
            (TechnicianVerificationStatus.SUSPENDED, "Suspended"),
        ]
    )
    reason = serializers.CharField(required=False, allow_blank=True, default="")


class TechnicianVerificationLogSerializer(serializers.ModelSerializer):
    actor_name = serializers.CharField(source="actor.full_name", read_only=True, default=None)

    class Meta:
        model = TechnicianVerificationLog
        fields = ("id", "actor_name", "action", "from_status", "to_status", "reason", "created_at")


class TechnicianOwnProfileSerializer(serializers.ModelSerializer):
    """Self-profile serializer for authenticated technicians (never exposes raw ID doc URL)."""

    phone_number = serializers.CharField(source="user.phone_number", read_only=True)
    full_name = serializers.CharField(source="user.full_name", read_only=True)
    profile_photo = serializers.ImageField(source="user.profile_photo", read_only=True)
    is_verified = serializers.BooleanField(read_only=True)
    has_id_document = serializers.SerializerMethodField()
    services = TechnicianServiceSerializer(many=True, read_only=True)
    service_areas = TechnicianServiceAreaSerializer(many=True, read_only=True)

    class Meta:
        model = TechnicianProfile
        fields = (
            "id",
            "phone_number",
            "full_name",
            "profile_photo",
            "bio",
            "years_experience",
            "verification_status",
            "verification_note",
            "is_verified",
            "id_document_type",
            "has_id_document",
            "is_available",
            "average_rating",
            "total_reviews",
            "verified_at",
            "services",
            "service_areas",
            "created_at",
        )
        read_only_fields = (
            "id",
            "phone_number",
            "full_name",
            "profile_photo",
            "verification_status",
            "verification_note",
            "is_verified",
            "id_document_type",
            "has_id_document",
            "average_rating",
            "total_reviews",
            "verified_at",
            "services",
            "service_areas",
            "created_at",
        )

    def get_has_id_document(self, obj) -> bool:
        return bool(obj.id_document)


class PublicTechnicianSerializer(serializers.ModelSerializer):
    """Public profile serializer — strictly omits personal phone/email and ID documents."""

    full_name = serializers.CharField(source="user.full_name", read_only=True)
    profile_photo = serializers.ImageField(source="user.profile_photo", read_only=True)
    is_verified = serializers.BooleanField(read_only=True)
    services = serializers.SerializerMethodField()
    service_areas = serializers.SerializerMethodField()

    class Meta:
        model = TechnicianProfile
        fields = (
            "id",
            "full_name",
            "profile_photo",
            "bio",
            "years_experience",
            "is_verified",
            "is_available",
            "average_rating",
            "total_reviews",
            "services",
            "service_areas",
        )

    @extend_schema_field(TechnicianServiceSerializer(many=True))
    def get_services(self, obj):
        active = [
            s for s in obj.services.all()
            if s.is_active and s.service.is_active and s.service.category.is_active
        ]
        return TechnicianServiceSerializer(active, many=True).data

    @extend_schema_field(TechnicianServiceAreaSerializer(many=True))
    def get_service_areas(self, obj):
        active = [a for a in obj.service_areas.all() if a.is_active]
        return TechnicianServiceAreaSerializer(active, many=True).data
