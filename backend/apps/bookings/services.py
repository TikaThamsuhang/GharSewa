"""Domain state machine and business logic for GHARSEWA bookings."""
from decimal import Decimal
from pathlib import Path

from django.db import transaction
from django.utils import timezone
from rest_framework import status

from apps.accounts.models import UserRole
from apps.notifications.models import NotificationType
from apps.notifications.services import create_notification
from apps.technicians.models import TechnicianService, TechnicianVerificationStatus
from common.exceptions import ServiceError
from .models import (
    AttachmentType,
    Booking,
    BookingActivityLog,
    BookingAttachment,
    BookingStatus,
    BookingType,
    UrgencyLevel,
)

CANCELLABLE_STATUSES = {
    BookingStatus.REQUESTED,
    BookingStatus.ACCEPTED,
    BookingStatus.INSPECTION_SCHEDULED,
    BookingStatus.INSPECTION_COMPLETED,
    BookingStatus.QUOTATION_SENT,
    BookingStatus.QUOTATION_REJECTED,
    BookingStatus.CONFIRMED,
}

ALLOWED_IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}
MAX_ATTACHMENT_SIZE_BYTES = 5 * 1024 * 1024


def record_booking_activity(
    *,
    booking: Booking,
    actor,
    action: str,
    from_status: str = "",
    to_status: str = "",
    note: str = "",
) -> BookingActivityLog:
    """Append an immutable entry to BookingActivityLog."""
    return BookingActivityLog.objects.create(
        booking=booking,
        actor=actor,
        action=action,
        from_status=from_status,
        to_status=to_status,
        note=note.strip(),
    )


def _require_customer(booking: Booking, user) -> None:
    if booking.customer_id != user.id:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only the customer who created this booking can perform this action.",
            status_code=status.HTTP_403_FORBIDDEN,
        )


def _require_assigned_technician(booking: Booking, user) -> None:
    if booking.technician.user_id != user.id:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only the assigned technician can perform this action.",
            status_code=status.HTTP_403_FORBIDDEN,
        )


def _require_participant(booking: Booking, user) -> None:
    if user.is_staff or user.role == UserRole.ADMIN:
        return
    if booking.customer_id != user.id and booking.technician.user_id != user.id:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="You do not have access to this booking.",
            status_code=status.HTTP_403_FORBIDDEN,
        )


def _transition(
    *,
    booking: Booking,
    expected_from: set[str],
    to_status: str,
    actor,
    action: str,
    note: str = "",
    update_fields: list[str] | None = None,
) -> Booking:
    if booking.status not in expected_from:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message=f"Cannot transition booking from {booking.status} to {to_status}.",
        )
    old_status = booking.status
    booking.status = to_status
    fields_to_save = ["status", "updated_at"]
    if update_fields:
        fields_to_save.extend(update_fields)
    booking.save(update_fields=fields_to_save)
    record_booking_activity(
        booking=booking,
        actor=actor,
        action=action,
        from_status=old_status,
        to_status=to_status,
        note=note,
    )
    return booking


@transaction.atomic
def create_booking(
    *,
    customer,
    technician,
    service,
    address,
    booking_type: str,
    problem_name: str = "",
    description: str = "",
    customer_notes: str = "",
    urgency: str = UrgencyLevel.NORMAL,
    preferred_datetime=None,
    service_latitude=None,
    service_longitude=None,
) -> Booking:
    """Create a booking request after validating verified technician, active service, and address ownership."""
    if customer.role != UserRole.CUSTOMER:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only customers can create booking requests.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    if address.user_id != customer.id or not address.is_active:
        raise ServiceError(
            code="INVALID_ADDRESS",
            message="Please select one of your active saved addresses.",
            field="address_id",
        )

    if (
        technician.verification_status != TechnicianVerificationStatus.VERIFIED
        or not technician.user.is_active
    ):
        raise ServiceError(
            code="TECHNICIAN_NOT_VERIFIED",
            message="Bookings can only be requested from verified active technicians.",
            field="technician_id",
        )

    if technician.user_id == customer.id:
        raise ServiceError(
            code="SELF_BOOKING_NOT_ALLOWED",
            message="You cannot book yourself.",
        )

    if not service.is_active or not service.category.is_active:
        raise ServiceError(
            code="SERVICE_INACTIVE",
            message="The selected service is currently inactive.",
            field="service_id",
        )

    if not TechnicianService.objects.filter(
        technician=technician, service=service, is_active=True
    ).exists():
        raise ServiceError(
            code="TECHNICIAN_SERVICE_UNAVAILABLE",
            message="This technician does not offer the selected service.",
            field="service_id",
        )

    booking = Booking.objects.create(
        customer=customer,
        technician=technician,
        service=service,
        address=address,
        booking_type=booking_type,
        problem_name=(problem_name or "").strip(),
        description=(description or "").strip(),
        customer_notes=(customer_notes or "").strip(),
        urgency=urgency or UrgencyLevel.NORMAL,
        preferred_datetime=preferred_datetime,
        service_latitude=service_latitude,
        service_longitude=service_longitude,
        status=BookingStatus.REQUESTED,
    )
    record_booking_activity(
        booking=booking,
        actor=customer,
        action="BOOKING_CREATED",
        from_status="",
        to_status=BookingStatus.REQUESTED,
        note=f"Created {booking_type} request.",
    )
    create_notification(
        user=technician.user,
        title="New Booking Request",
        body=f"{customer.full_name} requested {service.name}.",
        notification_type=NotificationType.BOOKING_REQUESTED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    return booking


@transaction.atomic
def accept_booking(*, booking: Booking, technician_user, note: str = "") -> Booking:
    _require_assigned_technician(booking, technician_user)
    updated = _transition(
        booking=booking,
        expected_from={BookingStatus.REQUESTED},
        to_status=BookingStatus.ACCEPTED,
        actor=technician_user,
        action="BOOKING_ACCEPTED",
        note=note or "Technician accepted the booking request.",
    )
    create_notification(
        user=booking.customer,
        title="Booking Accepted",
        body=f"{technician_user.full_name} accepted your {booking.service.name} request.",
        notification_type=NotificationType.BOOKING_ACCEPTED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    return updated


@transaction.atomic
def reject_booking(*, booking: Booking, technician_user, reason: str = "") -> Booking:
    _require_assigned_technician(booking, technician_user)
    booking.rejection_reason = reason.strip()
    updated = _transition(
        booking=booking,
        expected_from={BookingStatus.REQUESTED},
        to_status=BookingStatus.REJECTED,
        actor=technician_user,
        action="BOOKING_REJECTED",
        note=booking.rejection_reason or "Technician rejected the booking request.",
        update_fields=["rejection_reason"],
    )
    create_notification(
        user=booking.customer,
        title="Booking Rejected",
        body=f"{technician_user.full_name} declined your {booking.service.name} request.",
        notification_type=NotificationType.BOOKING_REJECTED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    return updated


@transaction.atomic
def schedule_inspection(
    *,
    booking: Booking,
    technician_user,
    inspection_scheduled_at,
    note: str = "",
) -> Booking:
    _require_assigned_technician(booking, technician_user)
    if booking.booking_type != BookingType.INSPECTION_FIRST:
        raise ServiceError(
            code="INVALID_BOOKING_TYPE",
            message="Inspection scheduling is only allowed for INSPECTION_FIRST bookings.",
        )
    booking.inspection_scheduled_at = inspection_scheduled_at
    return _transition(
        booking=booking,
        expected_from={BookingStatus.ACCEPTED},
        to_status=BookingStatus.INSPECTION_SCHEDULED,
        actor=technician_user,
        action="INSPECTION_SCHEDULED",
        note=note or f"Inspection scheduled for {inspection_scheduled_at.isoformat()}.",
        update_fields=["inspection_scheduled_at"],
    )


@transaction.atomic
def complete_inspection(
    *,
    booking: Booking,
    technician_user,
    inspection_notes: str = "",
) -> Booking:
    _require_assigned_technician(booking, technician_user)
    if booking.booking_type != BookingType.INSPECTION_FIRST:
        raise ServiceError(
            code="INVALID_BOOKING_TYPE",
            message="Inspection completion is only allowed for INSPECTION_FIRST bookings.",
        )
    booking.inspection_completed_at = timezone.now()
    booking.inspection_notes = inspection_notes.strip()
    return _transition(
        booking=booking,
        expected_from={BookingStatus.INSPECTION_SCHEDULED},
        to_status=BookingStatus.INSPECTION_COMPLETED,
        actor=technician_user,
        action="INSPECTION_COMPLETED",
        note=booking.inspection_notes or "Technician completed the on-site inspection.",
        update_fields=["inspection_completed_at", "inspection_notes"],
    )


@transaction.atomic
def propose_direct_agreement(
    *,
    booking: Booking,
    technician_user,
    agreed_price: Decimal,
    agreement_description: str,
) -> Booking:
    """
    Record a post-inspection direct price proposal from the technician.

    Booking remains INSPECTION_COMPLETED until the customer explicitly approves it.
    """
    _require_assigned_technician(booking, technician_user)
    if booking.booking_type != BookingType.INSPECTION_FIRST:
        raise ServiceError(
            code="INVALID_BOOKING_TYPE",
            message="Direct price agreement is only allowed for INSPECTION_FIRST bookings.",
        )
    if booking.status != BookingStatus.INSPECTION_COMPLETED:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message="Direct price agreement can only be proposed after inspection is completed.",
        )
    if agreed_price <= Decimal("0.00"):
        raise ServiceError(
            code="INVALID_PRICE",
            message="Agreed price must be greater than zero.",
            field="agreed_price",
        )

    booking.direct_agreed_price = agreed_price
    booking.direct_agreement_description = agreement_description.strip()
    booking.direct_agreement_proposed_by = technician_user
    booking.direct_agreement_proposed_at = timezone.now()
    booking.direct_agreement_approved_by = None
    booking.direct_agreement_approved_at = None
    booking.save(
        update_fields=[
            "direct_agreed_price",
            "direct_agreement_description",
            "direct_agreement_proposed_by",
            "direct_agreement_proposed_at",
            "direct_agreement_approved_by",
            "direct_agreement_approved_at",
            "updated_at",
        ]
    )
    record_booking_activity(
        booking=booking,
        actor=technician_user,
        action="DIRECT_AGREEMENT_PROPOSED",
        from_status=booking.status,
        to_status=booking.status,
        note=f"Proposed direct price NPR {agreed_price}: {booking.direct_agreement_description}",
    )
    return booking


@transaction.atomic
def approve_direct_agreement(*, booking: Booking, customer_user, note: str = "") -> Booking:
    """Customer approves a proposed direct price agreement, moving booking to CONFIRMED."""
    _require_customer(booking, customer_user)
    if booking.status != BookingStatus.INSPECTION_COMPLETED:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message="Direct agreement can only be approved when inspection is completed.",
        )
    if booking.direct_agreed_price is None or booking.direct_agreement_proposed_by is None:
        raise ServiceError(
            code="NO_DIRECT_AGREEMENT",
            message="No direct price agreement has been proposed by the technician yet.",
        )

    now = timezone.now()
    booking.direct_agreement_approved_by = customer_user
    booking.direct_agreement_approved_at = now
    booking.final_price = booking.direct_agreed_price
    booking.confirmed_datetime = now
    return _transition(
        booking=booking,
        expected_from={BookingStatus.INSPECTION_COMPLETED},
        to_status=BookingStatus.CONFIRMED,
        actor=customer_user,
        action="DIRECT_AGREEMENT_APPROVED",
        note=note or f"Customer approved direct price NPR {booking.direct_agreed_price}.",
        update_fields=[
            "direct_agreement_approved_by",
            "direct_agreement_approved_at",
            "final_price",
            "confirmed_datetime",
        ],
    )


@transaction.atomic
def start_work(*, booking: Booking, technician_user, note: str = "") -> Booking:
    _require_assigned_technician(booking, technician_user)
    return _transition(
        booking=booking,
        expected_from={BookingStatus.CONFIRMED},
        to_status=BookingStatus.IN_PROGRESS,
        actor=technician_user,
        action="WORK_STARTED",
        note=note or "Technician started the job.",
    )


@transaction.atomic
def complete_work(*, booking: Booking, technician_user, note: str = "") -> Booking:
    _require_assigned_technician(booking, technician_user)
    booking.technician_completed_at = timezone.now()
    updated = _transition(
        booking=booking,
        expected_from={BookingStatus.IN_PROGRESS},
        to_status=BookingStatus.COMPLETED,
        actor=technician_user,
        action="WORK_COMPLETED",
        note=note or "Technician marked the job as completed.",
        update_fields=["technician_completed_at"],
    )
    create_notification(
        user=booking.customer,
        title="Job Marked Completed",
        body=f"{technician_user.full_name} marked your {booking.service.name} job as completed. Please confirm.",
        notification_type=NotificationType.WORK_COMPLETED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    return updated


@transaction.atomic
def confirm_completion(*, booking: Booking, customer_user, note: str = "") -> Booking:
    _require_customer(booking, customer_user)
    if booking.status != BookingStatus.COMPLETED:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message="Completion can only be confirmed after the technician marks the job completed.",
        )
    if booking.customer_confirmed_at is not None:
        raise ServiceError(
            code="ALREADY_CONFIRMED",
            message="You have already confirmed completion of this booking.",
        )

    booking.customer_confirmed_at = timezone.now()
    booking.save(update_fields=["customer_confirmed_at", "updated_at"])
    record_booking_activity(
        booking=booking,
        actor=customer_user,
        action="COMPLETION_CONFIRMED",
        from_status=booking.status,
        to_status=booking.status,
        note=note or "Customer confirmed job completion.",
    )
    return booking


@transaction.atomic
def cancel_booking(*, booking: Booking, user, reason: str) -> Booking:
    _require_participant(booking, user)
    cleaned_reason = reason.strip()
    if not cleaned_reason:
        raise ServiceError(
            code="REASON_REQUIRED",
            message="Please provide a cancellation reason.",
            field="reason",
        )
    if booking.status == BookingStatus.REQUESTED and booking.customer_id != user.id:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Use reject instead of cancel for incoming requested bookings.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    booking.cancellation_reason = cleaned_reason
    booking.cancelled_by = user
    return _transition(
        booking=booking,
        expected_from=CANCELLABLE_STATUSES,
        to_status=BookingStatus.CANCELLED,
        actor=user,
        action="BOOKING_CANCELLED",
        note=cleaned_reason,
        update_fields=["cancellation_reason", "cancelled_by"],
    )


@transaction.atomic
def dispute_booking(*, booking: Booking, user, reason: str) -> Booking:
    _require_participant(booking, user)
    cleaned_reason = reason.strip()
    if not cleaned_reason:
        raise ServiceError(
            code="REASON_REQUIRED",
            message="Please provide a reason for raising a dispute.",
            field="reason",
        )
    if booking.status == BookingStatus.COMPLETED and booking.customer_confirmed_at is not None:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message="Cannot dispute a booking after customer completion sign-off.",
        )

    booking.dispute_reason = cleaned_reason
    return _transition(
        booking=booking,
        expected_from={BookingStatus.IN_PROGRESS, BookingStatus.COMPLETED},
        to_status=BookingStatus.DISPUTED,
        actor=user,
        action="BOOKING_DISPUTED",
        note=cleaned_reason,
        update_fields=["dispute_reason"],
    )


@transaction.atomic
def resolve_dispute(
    *,
    booking: Booking,
    admin_user,
    resolution_status: str,
    reason: str,
) -> Booking:
    """Admin-only dispute resolution transitioning DISPUTED -> COMPLETED or CANCELLED."""
    if not (admin_user.is_staff or admin_user.role == UserRole.ADMIN):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only authorised administrators can resolve disputes.",
            status_code=status.HTTP_403_FORBIDDEN,
        )
    if resolution_status not in {BookingStatus.COMPLETED, BookingStatus.CANCELLED}:
        raise ServiceError(
            code="INVALID_RESOLUTION_STATUS",
            message="Disputes can only be resolved as COMPLETED or CANCELLED.",
            field="status",
        )
    cleaned_reason = reason.strip()
    if not cleaned_reason:
        raise ServiceError(
            code="REASON_REQUIRED",
            message="A resolution reason is required.",
            field="reason",
        )

    booking.resolution_note = cleaned_reason
    booking.resolved_by = admin_user
    update_fields = ["resolution_note", "resolved_by"]
    if resolution_status == BookingStatus.CANCELLED:
        booking.cancellation_reason = cleaned_reason
        booking.cancelled_by = admin_user
        update_fields.extend(["cancellation_reason", "cancelled_by"])

    return _transition(
        booking=booking,
        expected_from={BookingStatus.DISPUTED},
        to_status=resolution_status,
        actor=admin_user,
        action="DISPUTE_RESOLVED",
        note=cleaned_reason,
        update_fields=update_fields,
    )


@transaction.atomic
def add_booking_attachment(
    *,
    booking: Booking,
    user,
    file,
    attachment_type: str,
    description: str = "",
) -> BookingAttachment:
    _require_participant(booking, user)
    ext = Path(file.name).suffix.lower()
    if ext not in ALLOWED_IMAGE_EXTENSIONS:
        raise ServiceError(
            code="INVALID_FILE_TYPE",
            message="Only JPG, PNG, and WEBP image attachments are allowed.",
            field="file",
        )
    if file.size > MAX_ATTACHMENT_SIZE_BYTES:
        raise ServiceError(
            code="FILE_TOO_LARGE",
            message="Attachment size must not exceed 5 MB.",
            field="file",
        )

    if attachment_type == AttachmentType.CUSTOMER_PHOTO and booking.customer_id != user.id:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only the customer can upload customer problem photos.",
            status_code=status.HTTP_403_FORBIDDEN,
        )
    if attachment_type in {AttachmentType.BEFORE_PHOTO, AttachmentType.AFTER_PHOTO} and booking.technician.user_id != user.id:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only the assigned technician can upload before/after work photos.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    attachment = BookingAttachment.objects.create(
        booking=booking,
        uploaded_by=user,
        file=file,
        attachment_type=attachment_type,
        description=description.strip(),
    )
    record_booking_activity(
        booking=booking,
        actor=user,
        action="ATTACHMENT_UPLOADED",
        from_status=booking.status,
        to_status=booking.status,
        note=f"Uploaded {attachment_type}.",
    )
    return attachment
