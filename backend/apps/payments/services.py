"""Business logic for payment recording, cash confirmation, and idempotency."""
from django.db import transaction
from django.utils import timezone
from rest_framework import status

from apps.accounts.models import UserRole
from apps.bookings.models import Booking, BookingStatus
from apps.bookings.services import record_booking_activity
from apps.notifications.models import NotificationType
from apps.notifications.services import create_notification
from common.exceptions import ServiceError
from .models import Payment, PaymentMethod, PaymentStatus

PAYABLE_BOOKING_STATUSES = {
    BookingStatus.CONFIRMED,
    BookingStatus.IN_PROGRESS,
    BookingStatus.COMPLETED,
}


@transaction.atomic
def confirm_cash_payment(
    *,
    booking: Booking,
    admin_user,
    notes: str = "",
    transaction_reference: str = "",
    idempotency_key: str | None = None,
) -> tuple[Payment, bool]:
    """
    Record and confirm a manual cash payment for a booking with idempotency protection.

    Returns (payment, created_or_newly_confirmed).
    """
    if not (admin_user.is_staff or admin_user.role == UserRole.ADMIN):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only administrators can confirm payment records.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    locked_booking = Booking.objects.select_for_update().select_related(
        "customer", "technician__user"
    ).get(pk=booking.pk)

    if locked_booking.status not in PAYABLE_BOOKING_STATUSES or locked_booking.final_price is None:
        raise ServiceError(
            code="BOOKING_NOT_PAYABLE",
            message="Payment can only be confirmed after a booking price has been approved.",
        )

    cleaned_key = idempotency_key.strip() if idempotency_key and idempotency_key.strip() else None
    if cleaned_key:
        existing_by_key = Payment.objects.filter(idempotency_key=cleaned_key).first()
        if existing_by_key:
            if existing_by_key.booking_id == locked_booking.id and existing_by_key.status == PaymentStatus.PAID:
                return existing_by_key, False
            raise ServiceError(
                code="DUPLICATE_IDEMPOTENCY_KEY",
                message="This idempotency key has already been used for another payment.",
                field="idempotency_key",
            )

    existing_payment = Payment.objects.select_for_update().filter(booking=locked_booking).first()
    if existing_payment and existing_payment.status == PaymentStatus.PAID:
        raise ServiceError(
            code="PAYMENT_ALREADY_CONFIRMED",
            message="Payment for this booking has already been confirmed.",
        )

    now = timezone.now()
    if existing_payment:
        existing_payment.amount = locked_booking.final_price
        existing_payment.payment_method = PaymentMethod.CASH
        existing_payment.status = PaymentStatus.PAID
        existing_payment.transaction_reference = transaction_reference.strip()
        existing_payment.idempotency_key = cleaned_key
        existing_payment.notes = notes.strip()
        existing_payment.confirmed_by = admin_user
        existing_payment.paid_at = now
        existing_payment.save()
        payment = existing_payment
    else:
        payment = Payment.objects.create(
            booking=locked_booking,
            amount=locked_booking.final_price,
            currency="NPR",
            payment_method=PaymentMethod.CASH,
            status=PaymentStatus.PAID,
            transaction_reference=transaction_reference.strip(),
            idempotency_key=cleaned_key,
            notes=notes.strip(),
            confirmed_by=admin_user,
            paid_at=now,
        )

    record_booking_activity(
        booking=locked_booking,
        actor=admin_user,
        action="PAYMENT_CONFIRMED",
        from_status=locked_booking.status,
        to_status=locked_booking.status,
        note=f"Confirmed CASH payment of NPR {payment.amount}.",
    )

    for recipient in (locked_booking.customer, locked_booking.technician.user):
        create_notification(
            user=recipient,
            title="Payment Confirmed",
            body=f"Payment of NPR {payment.amount} for booking {locked_booking.service.name} has been confirmed.",
            notification_type=NotificationType.PAYMENT_CONFIRMED,
            reference_id=locked_booking.id,
            reference_type="BOOKING",
        )

    return payment, True
