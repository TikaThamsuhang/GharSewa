"""Business logic for Technician profiles, verification security, and audit logging."""
from django.db import transaction
from django.utils import timezone
from rest_framework import status

from apps.accounts.models import UserRole
from apps.notifications.models import NotificationType
from apps.notifications.services import create_notification
from common.exceptions import ServiceError
from .models import (
    TechnicianProfile,
    TechnicianService,
    TechnicianServiceArea,
    TechnicianVerificationLog,
    TechnicianVerificationStatus,
)

ALLOWED_VERIFICATION_TRANSITIONS = {
    (TechnicianVerificationStatus.PENDING_VERIFICATION, TechnicianVerificationStatus.VERIFIED): "VERIFIED",
    (TechnicianVerificationStatus.PENDING_VERIFICATION, TechnicianVerificationStatus.REJECTED): "REJECTED",
    (TechnicianVerificationStatus.VERIFIED, TechnicianVerificationStatus.SUSPENDED): "SUSPENDED",
    (TechnicianVerificationStatus.SUSPENDED, TechnicianVerificationStatus.VERIFIED): "REINSTATED",
    (TechnicianVerificationStatus.REJECTED, TechnicianVerificationStatus.VERIFIED): "VERIFIED",
}


def get_or_create_technician_profile(user) -> TechnicianProfile:
    profile, _ = TechnicianProfile.objects.get_or_create(user=user)
    return profile


@transaction.atomic
def submit_verification_document(
    *,
    profile: TechnicianProfile,
    actor,
    id_document,
    id_document_type: str,
    id_document_number: str = "",
) -> TechnicianProfile:
    """
    Upload or resubmit citizenship/NID identity document.

    Rejected technicians may resubmit corrected documents, resetting their
    status to PENDING_VERIFICATION and logging the resubmission.
    """
    current_status = profile.verification_status
    if current_status == TechnicianVerificationStatus.SUSPENDED:
        raise ServiceError(
            code="TECHNICIAN_SUSPENDED",
            message="Suspended accounts cannot submit verification documents. Contact support.",
            status_code=status.HTTP_403_FORBIDDEN,
        )
    if current_status == TechnicianVerificationStatus.VERIFIED:
        raise ServiceError(
            code="ALREADY_VERIFIED",
            message="Your technician profile is already verified.",
        )

    action = (
        "RESUBMITTED"
        if current_status == TechnicianVerificationStatus.REJECTED
        else "SUBMITTED"
    )

    profile.id_document = id_document
    profile.id_document_type = id_document_type
    profile.id_document_number = id_document_number.strip()
    profile.verification_status = TechnicianVerificationStatus.PENDING_VERIFICATION
    if action == "RESUBMITTED":
        profile.verification_note = ""
    profile.save()

    TechnicianVerificationLog.objects.create(
        technician=profile,
        actor=actor,
        action=action,
        from_status=current_status,
        to_status=TechnicianVerificationStatus.PENDING_VERIFICATION,
        reason=f"Uploaded {id_document_type} document.",
    )
    return profile


@transaction.atomic
def admin_transition_verification(
    *,
    profile: TechnicianProfile,
    admin_user,
    new_status: str,
    reason: str = "",
) -> TechnicianProfile:
    """Validate and execute an admin verification decision with full audit logging."""
    if not (admin_user.is_staff or admin_user.role == UserRole.ADMIN):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only authorised administrators can perform verification decisions.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    old_status = profile.verification_status
    if old_status == new_status:
        return profile

    action = ALLOWED_VERIFICATION_TRANSITIONS.get((old_status, new_status))
    if not action:
        raise ServiceError(
            code="INVALID_VERIFICATION_TRANSITION",
            message=f"Cannot change verification status from {old_status} to {new_status}.",
        )

    cleaned_reason = reason.strip()
    if new_status in {TechnicianVerificationStatus.REJECTED, TechnicianVerificationStatus.SUSPENDED} and not cleaned_reason:
        raise ServiceError(
            code="REASON_REQUIRED",
            message=f"A reason is required when marking a technician as {new_status}.",
            field="reason",
        )

    if new_status == TechnicianVerificationStatus.VERIFIED and not profile.id_document:
        raise ServiceError(
            code="ID_DOCUMENT_REQUIRED",
            message="Cannot verify technician without an uploaded identity document.",
            field="id_document",
        )

    profile.verification_status = new_status
    profile.verification_note = cleaned_reason
    if new_status == TechnicianVerificationStatus.VERIFIED:
        profile.verified_at = timezone.now()
        profile.verified_by = admin_user
    profile.save()

    TechnicianVerificationLog.objects.create(
        technician=profile,
        actor=admin_user,
        action=action,
        from_status=old_status,
        to_status=new_status,
        reason=cleaned_reason,
    )
    create_notification(
        user=profile.user,
        title=f"Verification Status: {new_status}",
        body=cleaned_reason or f"Your technician verification status is now {new_status}.",
        notification_type=NotificationType.VERIFICATION_UPDATED,
        reference_id=profile.id,
        reference_type="TECHNICIAN",
    )
    return profile


def public_verified_technicians_queryset():
    """Return ONLY active, verified technicians eligible for public visibility & bookings."""
    return (
        TechnicianProfile.objects.select_related("user")
        .prefetch_related("services__service__category", "service_areas")
        .filter(
            verification_status=TechnicianVerificationStatus.VERIFIED,
            user__is_active=True,
        )
    )


def add_technician_service(*, profile: TechnicianProfile, service, description="", min_price=None, max_price=None) -> TechnicianService:
    if not service.is_active or not service.category.is_active:
        raise ServiceError(
            code="SERVICE_INACTIVE",
            message="Cannot list an inactive service.",
            field="service",
        )
    if min_price is not None and max_price is not None and min_price > max_price:
        raise ServiceError(
            code="INVALID_PRICE_RANGE",
            message="Minimum price cannot exceed maximum price.",
            field="min_price",
        )
    if TechnicianService.objects.filter(technician=profile, service=service).exists():
        raise ServiceError(
            code="DUPLICATE_SERVICE",
            message="You have already listed this service.",
            field="service",
        )

    return TechnicianService.objects.create(
        technician=profile,
        service=service,
        description=description.strip(),
        min_price=min_price,
        max_price=max_price,
    )


def add_technician_area(*, profile: TechnicianProfile, city: str, district: str, ward_number=None) -> TechnicianServiceArea:
    return TechnicianServiceArea.objects.create(
        technician=profile,
        city=city.strip(),
        district=district.strip(),
        ward_number=ward_number,
    )
