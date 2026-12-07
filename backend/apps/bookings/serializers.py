"""Serializers for Booking lifecycle, direct price agreements, attachments, and activity logs."""
from decimal import Decimal
from rest_framework import serializers

from apps.customers.models import Address
from apps.customers.serializers import AddressSerializer
from apps.services.models import Service
from apps.technicians.models import TechnicianProfile
from .models import (
    AttachmentType,
    Booking,
    BookingActivityLog,
    BookingAttachment,
    BookingStatus,
    BookingType,
    UrgencyLevel,
)


class BookingActivityLogSerializer(serializers.ModelSerializer):
    actor_name = serializers.CharField(source="actor.full_name", read_only=True, default=None)

    class Meta:
        model = BookingActivityLog
        fields = ("id", "actor_name", "action", "from_status", "to_status", "note", "created_at")


class BookingAttachmentSerializer(serializers.ModelSerializer):
    uploaded_by_name = serializers.CharField(source="uploaded_by.full_name", read_only=True, default=None)

    class Meta:
        model = BookingAttachment
        fields = ("id", "uploaded_by_name", "file", "attachment_type", "description", "created_at")


class BookingSerializer(serializers.ModelSerializer):
    customer_name = serializers.CharField(source="customer.full_name", read_only=True)
    customer_phone = serializers.CharField(source="customer.phone_number", read_only=True)
    customer_photo = serializers.ImageField(source="customer.profile_photo", read_only=True)
    technician_name = serializers.CharField(source="technician.user.full_name", read_only=True)
    technician_verified = serializers.BooleanField(source="technician.is_verified", read_only=True)
    technician_photo = serializers.ImageField(source="technician.user.profile_photo", read_only=True)
    service_name = serializers.CharField(source="service.name", read_only=True)
    address = AddressSerializer(read_only=True)
    attachments = BookingAttachmentSerializer(many=True, read_only=True)

    class Meta:
        model = Booking
        fields = (
            "id",
            "booking_type",
            "fulfillment_mode",
            "status",
            "customer_id",
            "customer_name",
            "customer_phone",
            "customer_photo",
            "technician_id",
            "technician_name",
            "technician_verified",
            "technician_photo",
            "service_id",
            "service_name",
            "problem_name",
            "address",
            "description",
            "customer_notes",
            "urgency",
            "preferred_datetime",
            "service_latitude",
            "service_longitude",
            "inspection_scheduled_at",
            "inspection_completed_at",
            "inspection_notes",
            "confirmed_datetime",
            "expires_at",
            "direct_agreed_price",
            "direct_agreement_description",
            "direct_agreement_proposed_at",
            "direct_agreement_approved_at",
            "final_price",
            "technician_completed_at",
            "customer_confirmed_at",
            "rejection_reason",
            "cancellation_reason",
            "dispute_reason",
            "resolution_note",
            "attachments",
            "created_at",
            "updated_at",
        )
        read_only_fields = fields


class BookingCreateSerializer(serializers.Serializer):
    technician_id = serializers.PrimaryKeyRelatedField(
        queryset=TechnicianProfile.objects.select_related("user").all(),
        source="technician",
    )
    service_id = serializers.PrimaryKeyRelatedField(
        queryset=Service.objects.select_related("category").all(),
        source="service",
    )
    address_id = serializers.PrimaryKeyRelatedField(
        queryset=Address.objects.all(),
        source="address",
    )
    booking_type = serializers.ChoiceField(
        choices=BookingType.choices,
        default=BookingType.QUOTE_REQUIRED,
    )
    problem_name = serializers.CharField(max_length=160, required=False, allow_blank=True, default="")
    description = serializers.CharField(required=False, allow_blank=True, default="")
    customer_notes = serializers.CharField(required=False, allow_blank=True, default="")
    urgency = serializers.ChoiceField(
        choices=UrgencyLevel.choices,
        default=UrgencyLevel.NORMAL,
    )
    preferred_datetime = serializers.DateTimeField(required=False, allow_null=True, default=None)
    service_latitude = serializers.DecimalField(
        max_digits=9, decimal_places=6, required=False, allow_null=True, default=None
    )
    service_longitude = serializers.DecimalField(
        max_digits=9, decimal_places=6, required=False, allow_null=True, default=None
    )


class OptionalNoteSerializer(serializers.Serializer):
    note = serializers.CharField(required=False, allow_blank=True, default="")


class ReasonSerializer(serializers.Serializer):
    reason = serializers.CharField()


class OptionalReasonSerializer(serializers.Serializer):
    reason = serializers.CharField(required=False, allow_blank=True, default="")


class ScheduleInspectionSerializer(serializers.Serializer):
    inspection_scheduled_at = serializers.DateTimeField()
    note = serializers.CharField(required=False, allow_blank=True, default="")


class CompleteInspectionSerializer(serializers.Serializer):
    inspection_notes = serializers.CharField(required=False, allow_blank=True, default="")


class DirectAgreementProposeSerializer(serializers.Serializer):
    agreed_price = serializers.DecimalField(
        max_digits=12,
        decimal_places=2,
        min_value=Decimal("0.01"),
    )
    agreement_description = serializers.CharField()


class ResolveDisputeSerializer(serializers.Serializer):
    status = serializers.ChoiceField(
        choices=[
            (BookingStatus.COMPLETED, "Completed"),
            (BookingStatus.CANCELLED, "Cancelled"),
        ]
    )
    reason = serializers.CharField()


class BookingAttachmentUploadSerializer(serializers.Serializer):
    file = serializers.ImageField()
    attachment_type = serializers.ChoiceField(choices=AttachmentType.choices)
    description = serializers.CharField(max_length=255, required=False, allow_blank=True, default="")
