"""Serializers for notifications and FCM device token registration."""
from rest_framework import serializers

from .models import DevicePlatform, DeviceToken, Notification


class NotificationSerializer(serializers.ModelSerializer):
    class Meta:
        model = Notification
        fields = (
            "id",
            "title",
            "body",
            "notification_type",
            "reference_id",
            "reference_type",
            "is_read",
            "read_at",
            "created_at",
        )
        read_only_fields = fields


class DeviceTokenRegisterSerializer(serializers.Serializer):
    fcm_token = serializers.CharField(max_length=512)
    platform = serializers.ChoiceField(choices=DevicePlatform.choices)


class DeviceTokenSerializer(serializers.ModelSerializer):
    class Meta:
        model = DeviceToken
        fields = ("id", "fcm_token", "platform", "is_active", "created_at", "updated_at")
        read_only_fields = fields
