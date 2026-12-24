"""Serializers for Booking lifecycle, direct price agreements, attachments, and activity logs."""
from decimal import Decimal
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema_field
from rest_framework import serializers

from apps.accounts.models import User, UserRole
from apps.accounts.serializers import NepalPhoneField
from apps.customers.models import Address
from apps.customers.serializers import AddressSerializer
from apps.services.models import Service
from apps.technicians.models import TechnicianProfile
from .models import (
    AttachmentType,
    Booking,
    BookingActivityLog,
    BookingAttachment,
    BookingBusinessModel,
    BookingSourceChannel,
    BookingStatus,
    BookingTechnicianAssignment,
    BookingType,
    UrgencyLevel,
)


class BookingActivityLogSerializer(serializers.ModelSerializer):
    actor_name = serializers.CharField(source="actor.full_name", read_only=True, default=None)
    decision_maker_name = serializers.CharField(source="decision_maker.full_name", read_only=True, default=None)
    decision_maker_role = serializers.CharField(source="decision_maker.role", read_only=True, default=None)
    recorded_by_name = serializers.CharField(source="recorded_by.full_name", read_only=True, default=None)

    class Meta:
        model = BookingActivityLog
        fields = (
            "id",
            "actor_name",
            "decision_maker_name",
            "decision_maker_role",
            "recorded_by_name",
            "communication_channel",
            "decision_timestamp",
            "action",
            "from_status",
            "to_status",
            "note",
            "created_at",
        )


class BookingAttachmentSerializer(serializers.ModelSerializer):
    uploaded_by_name = serializers.CharField(source="uploaded_by.full_name", read_only=True, default=None)
    provided_by_name = serializers.CharField(source="provided_by.full_name", read_only=True, default=None)
    provided_by_role = serializers.CharField(source="provided_by.role", read_only=True, default=None)

    class Meta:
        model = BookingAttachment
        fields = (
            "id",
            "uploaded_by_name",
            "provided_by_name",
            "provided_by_role",
            "source_channel",
            "file",
            "attachment_type",
            "description",
            "created_at",
        )


class BookingTechnicianAssignmentSerializer(serializers.ModelSerializer):
    technician_name = serializers.CharField(source="technician.user.full_name", read_only=True)
    technician_phone = serializers.CharField(source="technician.user.phone_number", read_only=True)
    assigned_by_name = serializers.CharField(source="assigned_by.full_name", read_only=True, default=None)

    class Meta:
        model = BookingTechnicianAssignment
        fields = (
            "id",
            "technician_id",
            "technician_name",
            "technician_phone",
            "assigned_by_name",
            "status",
            "is_current",
            "assignment_note",
            "decline_reason",
            "replacement_reason",
            "responded_at",
            "created_at",
        )


class BookingSerializer(serializers.ModelSerializer):
    customer_name = serializers.CharField(source="customer.full_name", read_only=True)
    customer_phone = serializers.CharField(source="customer.phone_number", read_only=True)
    customer_photo = serializers.ImageField(source="customer.profile_photo", read_only=True)
    technician_name = serializers.SerializerMethodField()
    technician_verified = serializers.SerializerMethodField()
    technician_photo = serializers.SerializerMethodField()
    technician_phone = serializers.SerializerMethodField()
    assigned_support_name = serializers.CharField(source="assigned_support.full_name", read_only=True, default=None)
    service_name = serializers.CharField(source="service.name", read_only=True)
    address = AddressSerializer(read_only=True)
    attachments = BookingAttachmentSerializer(many=True, read_only=True)
    payment_summary = serializers.SerializerMethodField()
    current_assignment_status = serializers.SerializerMethodField()

    def get_technician_name(self, obj) -> str:
        if not obj.technician_id:
            return ""
        return obj.technician.user.full_name

    def get_technician_verified(self, obj) -> bool:
        if not obj.technician_id:
            return False
        return obj.technician.is_verified

    @extend_schema_field(OpenApiTypes.URI)
    def get_technician_photo(self, obj) -> str | None:
        if not obj.technician_id or not obj.technician.user.profile_photo:
            return None
        request = self.context.get("request")
        url = obj.technician.user.profile_photo.url
        return request.build_absolute_uri(url) if request else url

    def get_technician_phone(self, obj) -> str:
        if not obj.technician_id:
            return ""
        return obj.technician.user.phone_number

    def get_current_assignment_status(self, obj) -> str:
        current = obj.technician_assignments.filter(is_current=True).first()
        return current.status if current else ""

    @extend_schema_field(OpenApiTypes.OBJECT)
    def get_payment_summary(self, obj) -> dict | None:
        try:
            payment = obj.payment
        except Exception:
            payment = None
        if not payment:
            return None
        request = self.context.get("request")
        receipt_url = None
        if payment.receipt_image:
            url = payment.receipt_image.url
            receipt_url = request.build_absolute_uri(url) if request else url
        return {
            "id": str(payment.id),
            "amount": str(payment.amount),
            "currency": payment.currency,
            "payment_method": payment.payment_method,
            "status": payment.status,
            "transaction_reference": payment.transaction_reference,
            "is_demo": payment.is_demo,
            "failure_reason": payment.failure_reason,
            "receipt_url": receipt_url,
            "paid_at": payment.paid_at.isoformat() if payment.paid_at else None,
        }

    def to_representation(self, instance):
        data = super().to_representation(instance)
        request = self.context.get("request")
        user = getattr(request, "user", None)
        if not user or not getattr(user, "is_authenticated", False):
            return data

        role = getattr(user, "role", "")
        is_staff_or_support = bool(user.is_staff or role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT})

        # Managed privacy rules enforced server-side
        if instance.business_model == BookingBusinessModel.MANAGED and not is_staff_or_support:
            if role == UserRole.CUSTOMER:
                data["technician_id"] = None
                data["technician_photo"] = None
                data["technician_phone"] = ""
                data["technician_name"] = (
                    "GHARSEWA Assigned Technician" if instance.technician_id else ""
                )
            elif role == UserRole.TECHNICIAN:
                # Hide customer's direct phone number and payment screenshot to keep coordination Support-mediated
                data["customer_phone"] = ""
                if isinstance(data.get("payment_summary"), dict):
                    data["payment_summary"] = {
                        **data["payment_summary"],
                        "receipt_url": None,
                    }
                # Before the technician accepts the assignment, withhold exact street address & map coordinates
                if instance.status in {
                    BookingStatus.REQUESTED,
                    BookingStatus.TECHNICIAN_ASSIGNED,
                    BookingStatus.TECHNICIAN_DECLINED,
                }:
                    data["service_latitude"] = None
                    data["service_longitude"] = None
                    data["location_landmark"] = ""
                    if isinstance(data.get("address"), dict):
                        data["address"] = {
                            **data["address"],
                            "street_address": "Exact street shared after accepting assignment",
                            "latitude": None,
                            "longitude": None,
                        }
        else:
            # Never leak technician phone number directly to customers even in non-support contexts unless support/admin
            if not is_staff_or_support and role == UserRole.CUSTOMER:
                data["technician_phone"] = ""

        return data

    class Meta:
        model = Booking
        fields = (
            "id",
            "booking_type",
            "business_model",
            "fulfillment_mode",
            "source_channel",
            "status",
            "customer_id",
            "customer_name",
            "customer_phone",
            "customer_photo",
            "technician_id",
            "technician_name",
            "technician_verified",
            "technician_photo",
            "technician_phone",
            "assigned_support_id",
            "assigned_support_name",
            "current_assignment_status",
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
            "location_landmark",
            "location_accuracy_meters",
            "inspection_fee",
            "inspection_fee_approved_at",
            "inspection_scheduled_at",
            "inspection_completed_at",
            "inspection_notes",
            "confirmed_datetime",
            "scheduled_appointment_at",
            "appointment_confirmed_at",
            "on_hold_reason",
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
            "payment_summary",
            "created_at",
            "updated_at",
        )
        read_only_fields = fields


class BookingCreateSerializer(serializers.Serializer):
    technician_id = serializers.PrimaryKeyRelatedField(
        queryset=TechnicianProfile.objects.select_related("user").all(),
        source="technician",
        required=False,
        allow_null=True,
        default=None,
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
    location_landmark = serializers.CharField(max_length=255, required=False, allow_blank=True, default="")
    location_accuracy_meters = serializers.FloatField(required=False, allow_null=True, default=None)
    source_channel = serializers.ChoiceField(
        choices=[BookingSourceChannel.APP, BookingSourceChannel.WEB],
        required=False,
        default=BookingSourceChannel.APP,
    )


class SupportCreateBookingSerializer(serializers.Serializer):
    """Support staff creates a booking manually for WhatsApp or Phone customers."""

    customer_id = serializers.PrimaryKeyRelatedField(
        queryset=User.objects.filter(role=UserRole.CUSTOMER),
        source="customer",
        required=False,
        allow_null=True,
        default=None,
    )
    customer_phone = NepalPhoneField(max_length=20, required=False, allow_blank=True, default="")
    customer_first_name = serializers.CharField(max_length=100, required=False, allow_blank=True, default="")
    customer_last_name = serializers.CharField(max_length=100, required=False, allow_blank=True, default="")
    service_id = serializers.PrimaryKeyRelatedField(
        queryset=Service.objects.select_related("category").all(),
        source="service",
    )
    address_id = serializers.PrimaryKeyRelatedField(
        queryset=Address.objects.all(),
        source="address",
        required=False,
        allow_null=True,
        default=None,
    )
    address_label = serializers.CharField(max_length=60, required=False, allow_blank=True, default="Home")
    street_address = serializers.CharField(max_length=255, required=False, allow_blank=True, default="")
    ward_number = serializers.IntegerField(min_value=1, max_value=35, required=False, allow_null=True, default=None)
    city = serializers.CharField(max_length=100, required=False, default="Ghorahi")
    district = serializers.CharField(max_length=100, required=False, default="Dang")
    source_channel = serializers.ChoiceField(
        choices=[
            BookingSourceChannel.WHATSAPP,
            BookingSourceChannel.PHONE,
            BookingSourceChannel.SUPPORT_CREATED,
            BookingSourceChannel.APP,
        ],
        default=BookingSourceChannel.PHONE,
    )
    booking_type = serializers.ChoiceField(
        choices=BookingType.choices,
        default=BookingType.QUOTE_REQUIRED,
    )
    problem_name = serializers.CharField(max_length=160, required=False, allow_blank=True, default="")
    description = serializers.CharField(required=False, allow_blank=True, default="")
    customer_notes = serializers.CharField(required=False, allow_blank=True, default="")
    urgency = serializers.ChoiceField(choices=UrgencyLevel.choices, default=UrgencyLevel.NORMAL)
    preferred_datetime = serializers.DateTimeField(required=False, allow_null=True, default=None)
    service_latitude = serializers.DecimalField(
        max_digits=9, decimal_places=6, required=False, allow_null=True, default=None
    )
    service_longitude = serializers.DecimalField(
        max_digits=9, decimal_places=6, required=False, allow_null=True, default=None
    )
    location_landmark = serializers.CharField(max_length=255, required=False, allow_blank=True, default="")
    inspection_fee = serializers.DecimalField(
        max_digits=10, decimal_places=2, min_value=Decimal("0.00"), required=False, default=Decimal("0.00")
    )


class SupportUpdateBookingSerializer(serializers.Serializer):
    """Support edits/completes missing customer request details prior to confirmation."""

    booking_type = serializers.ChoiceField(choices=BookingType.choices, required=False)
    problem_name = serializers.CharField(max_length=160, required=False, allow_blank=True)
    description = serializers.CharField(required=False, allow_blank=True)
    customer_notes = serializers.CharField(required=False, allow_blank=True)
    urgency = serializers.ChoiceField(choices=UrgencyLevel.choices, required=False)
    preferred_datetime = serializers.DateTimeField(required=False, allow_null=True)
    service_latitude = serializers.DecimalField(
        max_digits=9, decimal_places=6, required=False, allow_null=True
    )
    service_longitude = serializers.DecimalField(
        max_digits=9, decimal_places=6, required=False, allow_null=True
    )
    location_landmark = serializers.CharField(max_length=255, required=False, allow_blank=True)
    inspection_fee = serializers.DecimalField(
        max_digits=10, decimal_places=2, min_value=Decimal("0.00"), required=False
    )


class SupportAssignTechnicianSerializer(serializers.Serializer):
    technician_id = serializers.PrimaryKeyRelatedField(
        queryset=TechnicianProfile.objects.select_related("user").all(),
        source="technician",
    )
    note = serializers.CharField(required=False, allow_blank=True, default="")
    replacement_reason = serializers.CharField(required=False, allow_blank=True, default="")


class SupportConfirmAppointmentSerializer(serializers.Serializer):
    scheduled_appointment_at = serializers.DateTimeField()
    note = serializers.CharField(required=False, allow_blank=True, default="")


class BookingHoldSerializer(serializers.Serializer):
    reason = serializers.CharField()


class OptionalNoteSerializer(serializers.Serializer):
    note = serializers.CharField(required=False, allow_blank=True, default="")
    channel = serializers.ChoiceField(
        choices=["APP", "WEB", "WHATSAPP", "PHONE", "IN_PERSON", "INTERNAL"],
        required=False,
        default="",
    )
    decision_timestamp = serializers.DateTimeField(required=False, allow_null=True, default=None)


class ReasonSerializer(serializers.Serializer):
    reason = serializers.CharField()
    channel = serializers.ChoiceField(
        choices=["APP", "WEB", "WHATSAPP", "PHONE", "IN_PERSON", "INTERNAL"],
        required=False,
        default="",
    )
    decision_timestamp = serializers.DateTimeField(required=False, allow_null=True, default=None)


class OptionalReasonSerializer(serializers.Serializer):
    reason = serializers.CharField(required=False, allow_blank=True, default="")
    channel = serializers.ChoiceField(
        choices=["APP", "WEB", "WHATSAPP", "PHONE", "IN_PERSON", "INTERNAL"],
        required=False,
        default="",
    )
    decision_timestamp = serializers.DateTimeField(required=False, allow_null=True, default=None)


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


class SupportClaimBookingSerializer(serializers.Serializer):
    release = serializers.BooleanField(required=False, default=False)
    takeover = serializers.BooleanField(required=False, default=False)
    note = serializers.CharField(required=False, allow_blank=True, default="")


class SupportCommunicationNoteSerializer(serializers.Serializer):
    channel = serializers.ChoiceField(
        choices=["WHATSAPP", "PHONE", "IN_PERSON", "APP", "INTERNAL"],
        default="WHATSAPP",
    )
    party = serializers.ChoiceField(
        choices=["CUSTOMER", "TECHNICIAN", "INTERNAL"],
        default="CUSTOMER",
    )
    summary = serializers.CharField(max_length=160)
    notes = serializers.CharField(required=False, allow_blank=True, default="")


class BookingAttachmentUploadSerializer(serializers.Serializer):
    file = serializers.ImageField()
    attachment_type = serializers.ChoiceField(choices=AttachmentType.choices)
    description = serializers.CharField(max_length=255, required=False, allow_blank=True, default="")
    source_channel = serializers.ChoiceField(
        choices=["APP", "WEB", "WHATSAPP", "PHONE", "IN_PERSON"],
        required=False,
        default="",
    )
