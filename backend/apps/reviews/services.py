"""Business logic for submitting reviews and recalculating technician ratings."""
from decimal import Decimal, ROUND_HALF_UP

from django.db import transaction
from django.db.models import Avg, Count
from rest_framework import status

from apps.bookings.models import Booking, BookingStatus
from apps.bookings.services import record_booking_activity
from apps.notifications.models import NotificationType
from apps.notifications.services import create_notification
from common.exceptions import ServiceError
from .models import Review


def recalculate_technician_rating(technician) -> None:
    """Recompute average_rating and total_reviews from visible reviews."""
    stats = Review.objects.filter(technician=technician, is_visible=True).aggregate(
        avg=Avg("rating"),
        cnt=Count("id"),
    )
    count = stats["cnt"] or 0
    avg = stats["avg"]
    technician.total_reviews = count
    technician.average_rating = (
        Decimal(str(avg)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
        if avg is not None
        else Decimal("0.00")
    )
    technician.save(update_fields=["average_rating", "total_reviews", "updated_at"])


@transaction.atomic
def submit_review(*, booking: Booking, customer_user, rating: int, comment: str = "") -> Review:
    """Create a single review for a confirmed completed booking and update technician stats."""
    if booking.customer_id != customer_user.id:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only the booking customer can submit a review.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    if booking.status != BookingStatus.COMPLETED or booking.customer_confirmed_at is None:
        raise ServiceError(
            code="BOOKING_NOT_COMPLETED",
            message="You can only review a booking after confirming its completion.",
        )

    if Review.objects.filter(booking=booking).exists():
        raise ServiceError(
            code="REVIEW_ALREADY_EXISTS",
            message="A review has already been submitted for this booking.",
        )

    review = Review.objects.create(
        booking=booking,
        customer=customer_user,
        technician=booking.technician,
        rating=rating,
        comment=comment.strip(),
    )
    recalculate_technician_rating(booking.technician)

    record_booking_activity(
        booking=booking,
        actor=customer_user,
        action="REVIEW_SUBMITTED",
        from_status=booking.status,
        to_status=booking.status,
        note=f"Submitted {rating}-star review.",
    )
    create_notification(
        user=booking.technician.user,
        title="New Review Received",
        body=f"{customer_user.full_name} rated your service {rating}/5.",
        notification_type=NotificationType.GENERAL,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    return review
