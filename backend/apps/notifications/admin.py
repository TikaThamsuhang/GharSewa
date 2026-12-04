"""Django Admin registration for Notifications and DeviceTokens."""
from django.contrib import admin

from .models import DeviceToken, Notification


@admin.register(Notification)
class NotificationAdmin(admin.ModelAdmin):
    list_display = ("user", "title", "notification_type", "is_read", "created_at")
    list_filter = ("notification_type", "is_read")
    search_fields = ("user__phone_number", "title", "body")
    readonly_fields = ("id", "created_at", "updated_at")


@admin.register(DeviceToken)
class DeviceTokenAdmin(admin.ModelAdmin):
    list_display = ("user", "platform", "is_active", "updated_at")
    list_filter = ("platform", "is_active")
    search_fields = ("user__phone_number", "fcm_token")
    readonly_fields = ("id", "created_at", "updated_at")
