"""Business logic for customer complaints and admin resolution workflow."""
from django.db import transaction
from django.utils import timezone
from rest_framework import status

from apps.accounts.models import UserRole
from apps.bookings.models import Booking
from apps.bookings.services import record_booking_activity
from apps.notifications.models import NotificationType
from apps.notifications.services import create_notification
from common.exceptions import ServiceError
from .models import Complaint, ComplaintStatus


@transaction.atomic
def submit_complaint(*, booking: Booking, customer_user, subject: str, description: str) -> Complaint:
    if booking.customer_id != customer_user.id:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="You can only submit complaints for your own bookings.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    complaint = Complaint.objects.create(
        booking=booking,
        submitted_by=customer_user,
        subject=subject.strip(),
        description=description.strip(),
        status=ComplaintStatus.OPEN,
    )
    record_booking_activity(
        booking=booking,
        actor=customer_user,
        action="COMPLAINT_SUBMITTED",
        from_status=booking.status,
        to_status=booking.status,
        note=complaint.subject,
    )
    return complaint


@transaction.atomic
def admin_update_complaint(
    *,
    complaint: Complaint,
    admin_user,
    new_status: str,
    resolution_note: str = "",
) -> Complaint:
    if not (admin_user.is_staff or admin_user.role == UserRole.ADMIN):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only administrators can resolve complaints.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    cleaned_note = resolution_note.strip()
    if new_status in {ComplaintStatus.RESOLVED, ComplaintStatus.CLOSED} and not cleaned_note:
        raise ServiceError(
            code="REASON_REQUIRED",
            message="A resolution note is required when resolving or closing a complaint.",
            field="resolution_note",
        )

    complaint.status = new_status
    if cleaned_note:
        complaint.resolution_note = cleaned_note
    if new_status in {ComplaintStatus.RESOLVED, ComplaintStatus.CLOSED}:
        complaint.resolved_by = admin_user
        complaint.resolved_at = timezone.now()
    complaint.save()

    if new_status in {ComplaintStatus.RESOLVED, ComplaintStatus.CLOSED}:
        create_notification(
            user=complaint.submitted_by,
            title=f"Complaint {new_status.title()}",
            body=f"Your complaint '{complaint.subject}' has been marked {new_status}: {complaint.resolution_note}",
            notification_type=NotificationType.COMPLAINT_RESOLVED,
            reference_id=complaint.id,
            reference_type="COMPLAINT",
        )

    return complaint
