"""Business logic for Technician profiles, verification security, and audit logging."""
from datetime import timedelta
from django.db import transaction
from django.db.models import Q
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
    TechnicianUnavailablePeriod,
    TechnicianVerificationLog,
    TechnicianVerificationStatus,
    TechnicianWorkingSchedule,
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


def upsert_working_schedule(
    *,
    profile: TechnicianProfile,
    day_of_week: int,
    is_working: bool,
    start_time,
    end_time,
) -> TechnicianWorkingSchedule:
    schedule, _ = TechnicianWorkingSchedule.objects.update_or_create(
        technician=profile,
        day_of_week=day_of_week,
        defaults={
            "is_working": is_working,
            "start_time": start_time,
            "end_time": end_time,
        },
    )
    return schedule


def _matches_service_area(
    area: TechnicianServiceArea,
    *,
    city: str | None,
    district: str | None,
    ward_number: int | None,
) -> bool:
    if not area.is_active:
        return False
    if city and area.city.strip().lower() != city.strip().lower():
        return False
    if district and area.district.strip().lower() != district.strip().lower():
        return False
    if ward_number is not None and area.ward_number is not None and area.ward_number != ward_number:
        return False
    return True


def find_eligible_technicians_for_service(
    *,
    service,
    city: str | None = None,
    district: str | None = None,
    ward_number: int | None = None,
    target_dt=None,
    include_unmatched: bool = False,
) -> list[dict]:
    """
    Evaluate real technician eligibility using:
    1) Verified & active user account
    2) Active offered service
    3) Service area coverage (if specified)
    4) Manual availability toggle + working schedule for the target weekday/time
    5) Unavailable periods (leave/blocks)
    6) Overlapping active bookings within +/- 2 hours of target_dt

    When `include_unmatched=True`, all verified active technicians are returned
    with `eligible=False` and explicit mismatch reasons (used by Support Portal
    so newly approved technicians are never silently hidden).
    """
    from apps.bookings.models import Booking, BookingStatus

    qs = (
        TechnicianProfile.objects.select_related("user")
        .prefetch_related(
            "services__service__category",
            "service_areas",
            "working_schedules",
            "unavailable_periods",
        )
        .filter(
            verification_status=TechnicianVerificationStatus.VERIFIED,
            user__is_active=True,
        )
    )

    if not include_unmatched:
        qs = qs.filter(
            is_available=True,
            services__service=service,
            services__is_active=True,
        )
        area_filters = Q()
        has_area_filter = False
        if city:
            area_filters &= Q(service_areas__city__iexact=city.strip())
            has_area_filter = True
        if district:
            area_filters &= Q(service_areas__district__iexact=district.strip())
            has_area_filter = True
        if ward_number is not None:
            area_filters &= (
                Q(service_areas__ward_number=ward_number)
                | Q(service_areas__ward_number__isnull=True)
            )
            has_area_filter = True
        if has_area_filter:
            qs = qs.filter(area_filters & Q(service_areas__is_active=True))

    local_dt = timezone.localtime(target_dt) if target_dt else None
    weekday = local_dt.weekday() if local_dt else None
    local_time = local_dt.time() if local_dt else None

    active_overlap_statuses = {
        BookingStatus.TECHNICIAN_ASSIGNED,
        BookingStatus.TECHNICIAN_ACCEPTED,
        BookingStatus.INSPECTION_SCHEDULED,
        BookingStatus.INSPECTION_COMPLETED,
        BookingStatus.QUOTATION_SENT,
        BookingStatus.ESTIMATE_RECEIVED,
        BookingStatus.AWAITING_CUSTOMER_APPROVAL,
        BookingStatus.CONFIRMED,
        BookingStatus.IN_PROGRESS,
    }

    has_area_query = bool(city or district or ward_number is not None)
    location_parts = [p for p in (city, district) if p]
    if ward_number is not None:
        location_parts.append(f"Ward {ward_number}")
    location_label = ", ".join(location_parts)

    candidates = list(qs.distinct())
    results = []
    for tech in candidates:
        reasons = []
        active_services = [s for s in tech.services.all() if s.is_active]
        active_service_names = [s.service.name for s in active_services]
        matches_service = any(s.service_id == service.id for s in active_services)
        matches_category = any(
            s.service.category_id == service.category_id for s in active_services
        )
        active_areas = [a for a in tech.service_areas.all() if a.is_active]
        matches_area = (
            any(
                _matches_service_area(
                    a, city=city, district=district, ward_number=ward_number
                )
                for a in active_areas
            )
            if has_area_query
            else True
        )

        if include_unmatched:
            if not tech.is_available:
                reasons.append("Currently marked unavailable")
            if not matches_service:
                if active_service_names:
                    reasons.append(
                        f"Does not offer {service.name} (offers: {', '.join(active_service_names)})"
                    )
                else:
                    reasons.append(f"No services configured (needs {service.name})")
            if has_area_query and not matches_area:
                if not active_areas:
                    reasons.append("No active service area configured")
                else:
                    reasons.append(f"Does not cover {location_label}")

        # Schedule check when a target date/time is given
        if local_dt is not None:
            schedules = {s.day_of_week: s for s in tech.working_schedules.all()}
            if weekday in schedules:
                day_sched = schedules[weekday]
                if not day_sched.is_working:
                    reasons.append("Not working on selected day")
                elif not (day_sched.start_time <= local_time <= day_sched.end_time):
                    reasons.append("Outside configured working hours")

            # Unavailable periods
            if tech.unavailable_periods.filter(
                start_datetime__lte=target_dt,
                end_datetime__gte=target_dt,
            ).exists():
                reasons.append("Marked unavailable / on leave during requested time")

            # Overlapping confirmed/active jobs within +/- 2 hours
            window_start = target_dt - timedelta(hours=2)
            window_end = target_dt + timedelta(hours=2)
            overlapping = Booking.objects.filter(
                technician=tech,
                status__in=active_overlap_statuses,
            ).filter(
                Q(scheduled_appointment_at__range=(window_start, window_end))
                | Q(scheduled_appointment_at__isnull=True, preferred_datetime__range=(window_start, window_end))
                | Q(inspection_scheduled_at__range=(window_start, window_end))
            ).count()
            if overlapping > 0:
                reasons.append(f"Has {overlapping} overlapping active job(s)")
        else:
            # General availability: verify not currently blocked right now
            now = timezone.now()
            if tech.unavailable_periods.filter(start_datetime__lte=now, end_datetime__gte=now).exists():
                reasons.append("Currently marked unavailable / on leave")

        active_job_count = Booking.objects.filter(
            technician=tech,
            status__in=active_overlap_statuses,
        ).count()

        results.append(
            {
                "technician": tech,
                "eligible": len(reasons) == 0,
                "reasons": reasons,
                "active_job_count": active_job_count,
                "services": active_service_names,
                "is_available": tech.is_available,
                "matches_service": matches_service,
                "matches_category": matches_category,
            }
        )

    results.sort(
        key=lambda item: (
            not item["eligible"],
            not item["matches_service"],
            not item["matches_category"],
            item["active_job_count"],
            -item["technician"].average_rating,
            item["technician"].user.full_name.lower(),
        )
    )
    return results


def compute_aggregate_service_availability(
    *,
    service,
    city: str | None = None,
    district: str | None = None,
    ward_number: int | None = None,
    target_dt=None,
) -> dict:
    """
    Compute anonymized aggregate availability for customers (no pro identities exposed).
    """
    evaluated = find_eligible_technicians_for_service(
        service=service,
        city=city,
        district=district,
        ward_number=ward_number,
        target_dt=target_dt,
    )
    available_count = sum(1 for item in evaluated if item["eligible"])
    if available_count >= 2:
        availability_status = "AVAILABLE"
        label = "Available"
        message = "Verified GHARSEWA technicians are available for this service."
    elif available_count == 1:
        availability_status = "LIMITED"
        label = "Limited availability"
        message = "Limited slots available. Support will coordinate the earliest slot with you."
    else:
        availability_status = "UNAVAILABLE"
        label = "Unavailable"
        message = "No technician is currently available for that selection. Support can check alternative slots."

    return {
        "service_id": str(service.id),
        "service_name": service.name,
        "availability_status": availability_status,
        "label": label,
        "message": message,
        "eligible_capacity_band": "HIGH" if available_count >= 2 else ("LOW" if available_count == 1 else "NONE"),
    }
