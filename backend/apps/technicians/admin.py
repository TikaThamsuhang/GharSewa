"""Django Admin registration for Technician profiles, verification logs, and offerings."""
from django.contrib import admin, messages
from django.utils import timezone

from .models import (
    TechnicianProfile,
    TechnicianService,
    TechnicianServiceArea,
    TechnicianVerificationLog,
    TechnicianVerificationStatus,
)
from .services import admin_transition_verification
from common.exceptions import ServiceError


class TechnicianVerificationLogInline(admin.TabularInline):
    model = TechnicianVerificationLog
    extra = 0
    readonly_fields = ("actor", "action", "from_status", "to_status", "reason", "created_at")
    can_delete = False

    def has_add_permission(self, request, obj=None):
        return False


class TechnicianServiceInline(admin.TabularInline):
    model = TechnicianService
    extra = 0


class TechnicianServiceAreaInline(admin.TabularInline):
    model = TechnicianServiceArea
    extra = 0


@admin.register(TechnicianProfile)
class TechnicianProfileAdmin(admin.ModelAdmin):
    list_display = (
        "user",
        "verification_status",
        "is_available",
        "years_experience",
        "average_rating",
        "verified_at",
    )
    list_filter = ("verification_status", "is_available")
    search_fields = ("user__phone_number", "user__first_name", "user__last_name", "id_document_number")
    readonly_fields = ("id", "average_rating", "total_reviews", "verified_at", "verified_by", "created_at", "updated_at")
    inlines = [TechnicianServiceInline, TechnicianServiceAreaInline, TechnicianVerificationLogInline]
    actions = ["approve_selected_technicians"]

    def save_model(self, request, obj, form, change):
        if change and "verification_status" in form.changed_data:
            old_status = TechnicianProfile.objects.values_list("verification_status", flat=True).get(pk=obj.pk)
            new_status = obj.verification_status
            obj.verification_status = old_status
            super().save_model(request, obj, form, change)
            try:
                admin_transition_verification(
                    profile=obj,
                    admin_user=request.user,
                    new_status=new_status,
                    reason=obj.verification_note or f"Updated in Django Admin by {request.user}",
                )
            except ServiceError as exc:
                self.message_user(request, exc.error_message, level=messages.ERROR)
            return
        super().save_model(request, obj, form, change)

    @admin.action(description="Verify selected technicians (requires ID document)")
    def approve_selected_technicians(self, request, queryset):
        verified_count = 0
        for profile in queryset:
            try:
                admin_transition_verification(
                    profile=profile,
                    admin_user=request.user,
                    new_status=TechnicianVerificationStatus.VERIFIED,
                    reason="Verified via bulk admin action.",
                )
                verified_count += 1
            except ServiceError as exc:
                self.message_user(request, f"{profile}: {exc.error_message}", level=messages.WARNING)
        if verified_count:
            self.message_user(request, f"Successfully verified {verified_count} technician(s).", level=messages.SUCCESS)


@admin.register(TechnicianVerificationLog)
class TechnicianVerificationLogAdmin(admin.ModelAdmin):
    list_display = ("technician", "action", "from_status", "to_status", "actor", "created_at")
    list_filter = ("action", "to_status")
    readonly_fields = ("id", "technician", "actor", "action", "from_status", "to_status", "reason", "created_at")
