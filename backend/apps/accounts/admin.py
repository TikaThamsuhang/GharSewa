"""Django Admin registration for the custom User model."""
from django.contrib import admin
from django.contrib.auth.admin import UserAdmin as BaseUserAdmin

from .models import PhoneOTP, User


@admin.register(User)
class UserAdmin(BaseUserAdmin):
    list_display = (
        "phone_number",
        "full_name",
        "role",
        "phone_verified",
        "is_active",
        "is_staff",
        "created_at",
    )
    list_filter = ("role", "phone_verified", "is_active", "is_staff")
    search_fields = ("phone_number", "email", "first_name", "last_name")
    ordering = ("-created_at",)
    readonly_fields = ("id", "created_at", "updated_at", "last_login")

    fieldsets = (
        (None, {"fields": ("id", "phone_number", "password")}),
        ("Personal Info", {"fields": ("first_name", "last_name", "email", "profile_photo")}),
        ("Role & Verification", {"fields": ("role", "phone_verified")}),
        (
            "Permissions",
            {"fields": ("is_active", "is_staff", "is_superuser", "groups", "user_permissions")},
        ),
        ("Timestamps", {"fields": ("last_login", "created_at", "updated_at")}),
    )

    add_fieldsets = (
        (
            None,
            {
                "classes": ("wide",),
                "fields": (
                    "phone_number",
                    "email",
                    "first_name",
                    "last_name",
                    "role",
                    "phone_verified",
                    "password1",
                    "password2",
                ),
            },
        ),
    )


@admin.register(PhoneOTP)
class PhoneOTPAdmin(admin.ModelAdmin):
    list_display = ("user", "purpose", "attempts", "max_attempts", "is_used", "expires_at", "created_at")
    list_filter = ("purpose", "is_used")
    search_fields = ("user__phone_number",)
    readonly_fields = ("id", "user", "purpose", "code_hash", "expires_at", "attempts", "max_attempts", "is_used", "created_at", "updated_at")
