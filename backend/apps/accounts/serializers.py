"""Serializers for accounts and authentication endpoints."""
from django.core.exceptions import ValidationError as DjangoValidationError
from rest_framework import serializers

from common.validators import normalize_nepal_phone
from .models import User, UserRole


class UserSerializer(serializers.ModelSerializer):
    """Public/authenticated user representation."""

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
            "profile_photo",
            "created_at",
        )
        read_only_fields = fields


class UserUpdateSerializer(serializers.ModelSerializer):
    """Fields an authenticated user may update on their own account."""

    class Meta:
        model = User
        fields = ("first_name", "last_name", "email", "profile_photo")

    def validate_email(self, value):
        if not value or not value.strip():
            return None
        cleaned = value.strip().lower()
        qs = User.objects.filter(email__iexact=cleaned)
        if self.instance:
            qs = qs.exclude(pk=self.instance.pk)
        if qs.exists():
            raise serializers.ValidationError("An account with this email address already exists.")
        return cleaned


class NepalPhoneField(serializers.CharField):
    """Reusable serializer field that validates and normalizes Nepalese mobile numbers."""

    def to_internal_value(self, data):
        value = super().to_internal_value(data)
        try:
            return normalize_nepal_phone(value)
        except DjangoValidationError as exc:
            raise serializers.ValidationError(exc.message)


class RegisterSerializer(serializers.Serializer):
    phone_number = NepalPhoneField(max_length=20)
    password = serializers.CharField(write_only=True, min_length=8, style={"input_type": "password"})
    first_name = serializers.CharField(max_length=100, required=False, allow_blank=True, default="")
    last_name = serializers.CharField(max_length=100, required=False, allow_blank=True, default="")
    role = serializers.ChoiceField(
        choices=[
            (UserRole.CUSTOMER, "Customer"),
            (UserRole.TECHNICIAN, "Technician"),
        ],
        default=UserRole.CUSTOMER,
    )
    email = serializers.EmailField(required=False, allow_blank=True, allow_null=True)


class VerifyPhoneSerializer(serializers.Serializer):
    phone_number = NepalPhoneField(max_length=20)
    otp = serializers.RegexField(regex=r"^\d{6}$", error_messages={"invalid": "OTP must be a 6-digit code."})


class ResendOTPSerializer(serializers.Serializer):
    phone_number = NepalPhoneField(max_length=20)


class LoginSerializer(serializers.Serializer):
    phone_number = NepalPhoneField(max_length=20)
    password = serializers.CharField(write_only=True, style={"input_type": "password"})


class LogoutSerializer(serializers.Serializer):
    refresh = serializers.CharField()


class ChangePasswordSerializer(serializers.Serializer):
    old_password = serializers.CharField(write_only=True, style={"input_type": "password"})
    new_password = serializers.CharField(write_only=True, min_length=8, style={"input_type": "password"})
