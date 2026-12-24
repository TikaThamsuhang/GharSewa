"""Business logic for online payment verification, refunds, 5% commission, and weekly payouts."""
from datetime import date, timedelta
from decimal import Decimal

from django.conf import settings
from django.db import transaction
from django.db.models import Sum
from django.utils import timezone
from rest_framework import status

from apps.accounts.models import UserRole
from apps.admin_ops.models import CommissionBasis
from apps.bookings.models import Booking, BookingBusinessModel, BookingStatus
from apps.bookings.services import _ensure_support_ownership, record_booking_activity
from apps.notifications.models import NotificationType
from apps.notifications.services import create_notification, notify_support_staff
from common.business_model import get_platform_configuration
from common.exceptions import ServiceError
from .models import (
    EarningStatus,
    Payment,
    PaymentAttempt,
    PaymentMethod,
    PaymentRefund,
    PaymentStatus,
    PayoutStatus,
    TechnicianEarning,
    TechnicianPayout,
    TechnicianPayoutItem,
    TechnicianPayoutMethod,
)
from .providers import get_payment_provider

PAYABLE_BOOKING_STATUSES = {
    BookingStatus.CONFIRMED,
    BookingStatus.IN_PROGRESS,
    BookingStatus.WORK_SUBMITTED,
    BookingStatus.AWAITING_PAYMENT,
    BookingStatus.COMPLETED,
}


def get_payment_config() -> dict:
    """Expose active payment environment configuration without any secret credentials."""
    demo_enabled = bool(getattr(settings, "ENABLE_DEMO_PAYMENTS", False))
    methods = []
    if demo_enabled:
        methods.extend(
            [
                {
                    "code": PaymentMethod.ESEWA,
                    "label": "eSewa (Demo Simulation)",
                    "is_demo": True,
                },
                {
                    "code": PaymentMethod.KHALTI,
                    "label": "Khalti (Demo Simulation)",
                    "is_demo": True,
                },
                {
                    "code": PaymentMethod.BANK_TRANSFER,
                    "label": "Bank Transfer (Demo Simulation)",
                    "is_demo": True,
                },
                {
                    "code": PaymentMethod.DEMO,
                    "label": "Demo Payment (Instant Test)",
                    "is_demo": True,
                },
            ]
        )
    return {
        "demo_mode_enabled": demo_enabled,
        "currency": "NPR",
        "available_methods": methods,
    }


def _require_payment_customer(booking: Booking, customer_user) -> None:
    if booking.customer_id != customer_user.id:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only the customer who created this booking can pay for it.",
            status_code=status.HTTP_403_FORBIDDEN,
        )


@transaction.atomic
def initiate_online_payment(
    *,
    booking: Booking,
    customer_user,
    payment_method: str = PaymentMethod.DEMO,
    idempotency_key: str | None = None,
) -> Payment:
    """Create or refresh a server-tracked payment session in PROCESSING status."""
    locked_booking = Booking.objects.select_for_update().get(pk=booking.pk)
    _require_payment_customer(locked_booking, customer_user)

    if locked_booking.status != BookingStatus.AWAITING_PAYMENT or locked_booking.customer_confirmed_at is None:
        raise ServiceError(
            code="BOOKING_NOT_READY_FOR_PAYMENT",
            message="Payment is only available after completed work has been reviewed and approved.",
        )

    if locked_booking.final_price is None or locked_booking.final_price <= Decimal("0.00"):
        raise ServiceError(
            code="INVALID_PAYABLE_AMOUNT",
            message="This booking does not have a valid approved final amount.",
        )

    existing_payment = Payment.objects.select_for_update().filter(booking=locked_booking).first()
    if existing_payment and existing_payment.status == PaymentStatus.PAID:
        raise ServiceError(
            code="PAYMENT_ALREADY_CONFIRMED",
            message="Payment for this booking has already been verified.",
        )

    provider = get_payment_provider(payment_method)
    init_res = provider.initiate(
        booking_id=str(locked_booking.id),
        customer_id=str(customer_user.id),
        amount=locked_booking.final_price,
        currency="NPR",
    )

    cleaned_key = idempotency_key.strip() if idempotency_key and idempotency_key.strip() else None
    if existing_payment:
        existing_payment.amount = locked_booking.final_price
        existing_payment.currency = "NPR"
        existing_payment.payment_method = init_res.payment_method
        existing_payment.status = PaymentStatus.PROCESSING
        existing_payment.is_demo = init_res.is_demo
        existing_payment.transaction_reference = init_res.transaction_reference
        existing_payment.failure_reason = ""
        existing_payment.provider_payload = init_res.provider_payload
        existing_payment.idempotency_key = cleaned_key
        existing_payment.save()
        payment = existing_payment
    else:
        payment = Payment.objects.create(
            booking=locked_booking,
            amount=locked_booking.final_price,
            currency="NPR",
            payment_method=init_res.payment_method,
            status=PaymentStatus.PROCESSING,
            is_demo=init_res.is_demo,
            transaction_reference=init_res.transaction_reference,
            provider_payload=init_res.provider_payload,
            idempotency_key=cleaned_key,
        )

    PaymentAttempt.objects.create(
        booking=locked_booking,
        payment=payment,
        payment_method=payment.payment_method,
        amount=payment.amount,
        currency=payment.currency,
        status=PaymentStatus.PROCESSING,
        is_demo=payment.is_demo,
        transaction_reference=payment.transaction_reference,
        idempotency_key=cleaned_key or "",
        provider_payload={"provider": payment.payment_method, "stage": "INITIATED"},
    )
    record_booking_activity(
        booking=locked_booking,
        actor=customer_user,
        action="PAYMENT_INITIATED",
        from_status=locked_booking.status,
        to_status=locked_booking.status,
        note=f"Initiated {payment.payment_method} payment ({payment.transaction_reference}) for NPR {payment.amount}.",
    )
    return payment


@transaction.atomic
def verify_online_payment(
    *,
    booking: Booking,
    customer_user,
    payment_method: str,
    transaction_reference: str,
    outcome: str = "SUCCESS",
    amount: Decimal | None = None,
    currency: str = "NPR",
    failure_reason: str = "",
    idempotency_key: str | None = None,
) -> tuple[Payment, Booking, bool]:
    """
    Server-side transaction verification with idempotency and booking completion gating.

    Returns (payment, booking, newly_verified).
    """
    locked_booking = Booking.objects.select_for_update().get(pk=booking.pk)
    _require_payment_customer(locked_booking, customer_user)

    cleaned_ref = transaction_reference.strip()
    cleaned_key = idempotency_key.strip() if idempotency_key and idempotency_key.strip() else None

    if cleaned_key:
        existing_by_key = Payment.objects.filter(idempotency_key=cleaned_key).first()
        if existing_by_key:
            if existing_by_key.booking_id == locked_booking.id and existing_by_key.status == PaymentStatus.PAID:
                return existing_by_key, locked_booking, False
            if existing_by_key.booking_id != locked_booking.id:
                raise ServiceError(
                    code="DUPLICATE_IDEMPOTENCY_KEY",
                    message="This idempotency key has already been used for another payment.",
                    field="idempotency_key",
                )

    payment = Payment.objects.select_for_update().filter(booking=locked_booking).first()
    if payment and payment.status == PaymentStatus.PAID:
        if payment.transaction_reference == cleaned_ref:
            return payment, locked_booking, False
        raise ServiceError(
            code="PAYMENT_ALREADY_CONFIRMED",
            message="Payment for this booking has already been verified.",
        )

    if locked_booking.status != BookingStatus.AWAITING_PAYMENT or locked_booking.customer_confirmed_at is None:
        raise ServiceError(
            code="BOOKING_NOT_READY_FOR_PAYMENT",
            message="Payment verification requires the booking to be in awaiting payment status.",
        )

    if locked_booking.final_price is None or locked_booking.final_price <= Decimal("0.00"):
        raise ServiceError(
            code="INVALID_PAYABLE_AMOUNT",
            message="Booking final amount is missing or invalid.",
        )

    if not payment or payment.transaction_reference != cleaned_ref:
        raise ServiceError(
            code="PAYMENT_REFERENCE_MISMATCH",
            message="No matching initiated payment transaction was found for this booking.",
            field="transaction_reference",
        )

    if currency.strip().upper() != "NPR":
        raise ServiceError(
            code="CURRENCY_MISMATCH",
            message="Only NPR payments are supported.",
            field="currency",
        )

    if amount is not None and amount != locked_booking.final_price:
        raise ServiceError(
            code="AMOUNT_MISMATCH",
            message="Submitted amount does not match the approved payable booking amount.",
            field="amount",
        )

    provider = get_payment_provider(payment_method)
    result = provider.verify(
        booking_id=str(locked_booking.id),
        customer_id=str(customer_user.id),
        expected_amount=locked_booking.final_price,
        expected_currency="NPR",
        transaction_reference=cleaned_ref,
        stored_payload=payment.provider_payload or {},
        outcome=outcome,
        failure_reason=failure_reason,
    )

    PaymentAttempt.objects.create(
        booking=locked_booking,
        payment=payment,
        payment_method=provider.method,
        amount=locked_booking.final_price,
        currency="NPR",
        status=result.payment_status,
        is_demo=provider.is_demo,
        transaction_reference=cleaned_ref,
        provider_reference=result.provider_reference,
        idempotency_key=cleaned_key or "",
        failure_reason=result.failure_reason,
        provider_payload=result.metadata,
    )

    if not result.verified:
        payment.status = result.payment_status
        payment.failure_reason = result.failure_reason
        payment.save(update_fields=["status", "failure_reason", "updated_at"])
        record_booking_activity(
            booking=locked_booking,
            actor=customer_user,
            action=f"PAYMENT_{result.payment_status}",
            from_status=locked_booking.status,
            to_status=locked_booking.status,
            note=result.failure_reason,
        )
        if result.payment_status == PaymentStatus.FAILED and locked_booking.business_model == BookingBusinessModel.MANAGED:
            notify_support_staff(
                title="Customer Payment Failed",
                body=f"Payment failed for {locked_booking.service.name}: {result.failure_reason}",
                notification_type=NotificationType.PAYMENT_FAILED,
                reference_id=locked_booking.id,
                reference_type="BOOKING",
                assigned_support=locked_booking.assigned_support,
            )
        return payment, locked_booking, False

    now = timezone.now()
    payment.amount = locked_booking.final_price
    payment.currency = "NPR"
    payment.payment_method = provider.method
    payment.status = PaymentStatus.PAID
    payment.is_demo = provider.is_demo
    payment.provider_reference = result.provider_reference
    payment.failure_reason = ""
    if cleaned_key:
        payment.idempotency_key = cleaned_key
    payment.confirmed_by = customer_user
    payment.paid_at = now
    payment.save()

    old_status = locked_booking.status
    locked_booking.status = BookingStatus.COMPLETED
    locked_booking.save(update_fields=["status", "updated_at"])

    record_booking_activity(
        booking=locked_booking,
        actor=customer_user,
        action="PAYMENT_VERIFIED_COMPLETED",
        from_status=old_status,
        to_status=BookingStatus.COMPLETED,
        note=(
            f"Verified {payment.payment_method} payment of NPR {payment.amount} "
            f"(Ref: {payment.transaction_reference}). Booking marked COMPLETED."
        ),
    )

    earning = create_earning_for_paid_booking(
        booking=locked_booking,
        payment=payment,
        actor=customer_user,
    )

    recipients = [locked_booking.customer]
    if locked_booking.technician_id:
        recipients.append(locked_booking.technician.user)
    for recipient in recipients:
        create_notification(
            user=recipient,
            title="Payment Confirmed",
            body=(
                f"Payment of NPR {payment.amount} for {locked_booking.service.name} has been verified "
                f"(Ref: {payment.transaction_reference}). Booking is now completed."
            ),
            notification_type=NotificationType.PAYMENT_CONFIRMED,
            reference_id=locked_booking.id,
            reference_type="BOOKING",
        )
    if earning is not None and locked_booking.technician_id:
        create_notification(
            user=locked_booking.technician.user,
            title="Earning Recorded",
            body=(
                f"Gross NPR {earning.gross_amount}, {earning.commission_rate_percent}% commission NPR {earning.commission_amount}, "
                f"net earning NPR {earning.net_earning} for {locked_booking.service.name} (Mon–Sun weekly cycle)."
            ),
            notification_type=NotificationType.EARNING_CREATED,
            reference_id=locked_booking.id,
            reference_type="BOOKING",
        )

    return payment, locked_booking, True


@transaction.atomic
def support_record_demo_payment(
    *,
    booking: Booking,
    support_user,
    payment_method: str = PaymentMethod.DEMO,
    channel: str = "WHATSAPP",
    notes: str = "",
) -> tuple[Payment, Booking]:
    """
    Dev-only helper allowing Customer Support to simulate customer payment completion
    end-to-end when `ENABLE_DEMO_PAYMENTS=True`. Always marks `is_demo=True`.
    """
    if not bool(getattr(settings, "ENABLE_DEMO_PAYMENTS", False)):
        raise ServiceError(
            code="DEMO_PAYMENTS_DISABLED",
            message="Demo payment recording is disabled in this environment.",
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
        )
    if not (support_user.is_staff or support_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only Customer Support or Administrators can record demo payments.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    locked_booking = Booking.objects.select_for_update().get(pk=booking.pk)
    if locked_booking.status != BookingStatus.AWAITING_PAYMENT or locked_booking.customer_confirmed_at is None:
        raise ServiceError(
            code="BOOKING_NOT_READY_FOR_PAYMENT",
            message="Demo payment can only be recorded after work completion has been confirmed (AWAITING_PAYMENT).",
        )
    if locked_booking.final_price is None or locked_booking.final_price <= Decimal("0.00"):
        raise ServiceError(
            code="INVALID_PAYABLE_AMOUNT",
            message="Booking final amount is missing or invalid.",
        )

    provider = get_payment_provider(payment_method)
    init_res = provider.initiate(
        booking_id=str(locked_booking.id),
        customer_id=str(locked_booking.customer_id),
        amount=locked_booking.final_price,
        currency="NPR",
    )
    existing_payment = Payment.objects.select_for_update().filter(booking=locked_booking).first()
    if existing_payment and existing_payment.status == PaymentStatus.PAID:
        raise ServiceError(
            code="PAYMENT_ALREADY_CONFIRMED",
            message="Payment for this booking has already been verified.",
        )

    if existing_payment:
        existing_payment.amount = locked_booking.final_price
        existing_payment.currency = "NPR"
        existing_payment.payment_method = init_res.payment_method
        existing_payment.status = PaymentStatus.PROCESSING
        existing_payment.is_demo = True
        existing_payment.transaction_reference = init_res.transaction_reference
        existing_payment.failure_reason = ""
        existing_payment.provider_payload = init_res.provider_payload
        existing_payment.save()
        payment = existing_payment
    else:
        payment = Payment.objects.create(
            booking=locked_booking,
            amount=locked_booking.final_price,
            currency="NPR",
            payment_method=init_res.payment_method,
            status=PaymentStatus.PROCESSING,
            is_demo=True,
            transaction_reference=init_res.transaction_reference,
            provider_payload=init_res.provider_payload,
        )

    result = provider.verify(
        booking_id=str(locked_booking.id),
        customer_id=str(locked_booking.customer_id),
        expected_amount=locked_booking.final_price,
        expected_currency="NPR",
        transaction_reference=payment.transaction_reference,
        stored_payload=payment.provider_payload,
        outcome="SUCCESS",
    )
    now = timezone.now()
    payment.status = PaymentStatus.PAID
    payment.is_demo = True
    payment.provider_reference = result.provider_reference
    payment.confirmed_by = support_user
    payment.notes = (notes or f"Demo payment recorded by Support via {channel} (no real money).").strip()
    payment.paid_at = now
    payment.save()

    PaymentAttempt.objects.create(
        booking=locked_booking,
        payment=payment,
        payment_method=payment.payment_method,
        amount=payment.amount,
        currency="NPR",
        status=PaymentStatus.PAID,
        is_demo=True,
        transaction_reference=payment.transaction_reference,
        provider_reference=result.provider_reference,
        provider_payload={"provider": payment.payment_method, "recorded_by_support": str(support_user.id), "channel": channel},
    )

    old_status = locked_booking.status
    locked_booking.status = BookingStatus.COMPLETED
    locked_booking.save(update_fields=["status", "updated_at"])

    record_booking_activity(
        booking=locked_booking,
        actor=support_user,
        decision_maker=locked_booking.customer,
        recorded_by=support_user,
        communication_channel=channel,
        action="PAYMENT_VERIFIED_COMPLETED",
        from_status=old_status,
        to_status=BookingStatus.COMPLETED,
        note=(
            f"[DEMO] Recorded {payment.payment_method} payment of NPR {payment.amount} "
            f"(Ref: {payment.transaction_reference}) via {channel}. Booking marked COMPLETED."
        ),
    )

    create_earning_for_paid_booking(
        booking=locked_booking,
        payment=payment,
        actor=support_user,
    )
    for recipient in [locked_booking.customer, *([locked_booking.technician.user] if locked_booking.technician_id else [])]:
        create_notification(
            user=recipient,
            title="Payment Confirmed (Demo)",
            body=f"Demo payment of NPR {payment.amount} verified for {locked_booking.service.name} ({payment.transaction_reference}).",
            notification_type=NotificationType.PAYMENT_CONFIRMED,
            reference_id=locked_booking.id,
            reference_type="BOOKING",
        )
    return payment, locked_booking


ALLOWED_MANUAL_PAYMENT_METHODS = {
    PaymentMethod.ESEWA,
    PaymentMethod.KHALTI,
    PaymentMethod.BANK_TRANSFER,
    PaymentMethod.CASH,
}


@transaction.atomic
def confirm_manual_payment(
    *,
    booking: Booking,
    support_user,
    payment_method: str = PaymentMethod.BANK_TRANSFER,
    channel: str = "WHATSAPP",
    transaction_reference: str = "",
    notes: str = "",
    receipt_image=None,
    idempotency_key: str | None = None,
) -> tuple[Payment, Booking]:
    """
    Record and confirm a real customer payment received offline (e.g., WhatsApp QR,
    Bank Transfer, eSewa, Khalti, or Cash) by Customer Support or Admin.

    Not gated on ENABLE_DEMO_PAYMENTS. Always marks `is_demo=False`, completes the
    booking, creates the technician earning (commission deducted), logs booking
    activity, and notifies both customer and technician.
    """
    if not (support_user.is_staff or support_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only Customer Support or Administrators can confirm manual payments.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    normalized_method = (payment_method or "").strip().upper()
    if normalized_method not in ALLOWED_MANUAL_PAYMENT_METHODS:
        raise ServiceError(
            code="UNSUPPORTED_PAYMENT_METHOD",
            message=f"Unsupported manual payment method '{payment_method}'.",
            field="payment_method",
        )
    normalized_channel = (channel or "WHATSAPP").strip().upper()

    locked_booking = Booking.objects.select_for_update().get(pk=booking.pk)
    _ensure_support_ownership(locked_booking, support_user)

    cleaned_key = idempotency_key.strip() if idempotency_key and idempotency_key.strip() else None
    if cleaned_key:
        existing_by_key = Payment.objects.filter(idempotency_key=cleaned_key).first()
        if existing_by_key:
            if existing_by_key.booking_id == locked_booking.id and existing_by_key.status == PaymentStatus.PAID:
                return existing_by_key, locked_booking
            raise ServiceError(
                code="DUPLICATE_IDEMPOTENCY_KEY",
                message="This idempotency key has already been used for another payment.",
                field="idempotency_key",
            )

    existing_payment = Payment.objects.select_for_update().filter(booking=locked_booking).first()
    if existing_payment and existing_payment.status == PaymentStatus.PAID:
        raise ServiceError(
            code="PAYMENT_ALREADY_CONFIRMED",
            message="Payment for this booking has already been verified.",
        )

    if locked_booking.status != BookingStatus.AWAITING_PAYMENT or locked_booking.customer_confirmed_at is None:
        raise ServiceError(
            code="BOOKING_NOT_READY_FOR_PAYMENT",
            message="Manual payment can only be confirmed after completed work has been approved (AWAITING_PAYMENT).",
        )
    if locked_booking.final_price is None or locked_booking.final_price <= Decimal("0.00"):
        raise ServiceError(
            code="INVALID_PAYABLE_AMOUNT",
            message="Booking final amount is missing or invalid.",
        )

    now = timezone.now()
    cleaned_ref = transaction_reference.strip()
    cleaned_notes = notes.strip() or f"{normalized_method.replace('_', ' ').title()} payment confirmed by Support via {normalized_channel}."

    if existing_payment:
        existing_payment.amount = locked_booking.final_price
        existing_payment.currency = "NPR"
        existing_payment.payment_method = normalized_method
        existing_payment.status = PaymentStatus.PAID
        existing_payment.is_demo = False
        existing_payment.transaction_reference = cleaned_ref
        existing_payment.provider_reference = ""
        existing_payment.failure_reason = ""
        existing_payment.notes = cleaned_notes
        existing_payment.confirmed_by = support_user
        existing_payment.paid_at = now
        if cleaned_key:
            existing_payment.idempotency_key = cleaned_key
        if receipt_image is not None:
            existing_payment.receipt_image = receipt_image
        existing_payment.save()
        payment = existing_payment
    else:
        payment = Payment.objects.create(
            booking=locked_booking,
            amount=locked_booking.final_price,
            currency="NPR",
            payment_method=normalized_method,
            status=PaymentStatus.PAID,
            is_demo=False,
            transaction_reference=cleaned_ref,
            idempotency_key=cleaned_key,
            notes=cleaned_notes,
            receipt_image=receipt_image,
            confirmed_by=support_user,
            paid_at=now,
        )

    PaymentAttempt.objects.create(
        booking=locked_booking,
        payment=payment,
        payment_method=payment.payment_method,
        amount=payment.amount,
        currency="NPR",
        status=PaymentStatus.PAID,
        is_demo=False,
        transaction_reference=cleaned_ref,
        idempotency_key=cleaned_key or "",
        provider_payload={
            "confirmed_by_support": str(support_user.id),
            "channel": normalized_channel,
            "has_receipt": bool(payment.receipt_image),
        },
    )

    old_status = locked_booking.status
    locked_booking.status = BookingStatus.COMPLETED
    locked_booking.save(update_fields=["status", "updated_at"])

    ref_suffix = f" (Ref: {cleaned_ref})" if cleaned_ref else ""
    receipt_suffix = " [Receipt uploaded]" if payment.receipt_image else ""
    record_booking_activity(
        booking=locked_booking,
        actor=support_user,
        decision_maker=locked_booking.customer,
        recorded_by=support_user,
        communication_channel=normalized_channel,
        action="PAYMENT_VERIFIED_COMPLETED",
        from_status=old_status,
        to_status=BookingStatus.COMPLETED,
        note=(
            f"Confirmed {payment.payment_method} payment of NPR {payment.amount}"
            f"{ref_suffix} via {normalized_channel}.{receipt_suffix} Booking marked COMPLETED."
        ),
    )

    earning = create_earning_for_paid_booking(
        booking=locked_booking,
        payment=payment,
        actor=support_user,
    )

    method_display = payment.get_payment_method_display()
    for recipient in [locked_booking.customer, *([locked_booking.technician.user] if locked_booking.technician_id else [])]:
        create_notification(
            user=recipient,
            title="Payment Completed",
            body=(
                f"Payment of NPR {payment.amount} via {method_display} for {locked_booking.service.name} "
                f"has been confirmed{ref_suffix}. Booking is now completed."
            ),
            notification_type=NotificationType.PAYMENT_CONFIRMED,
            reference_id=locked_booking.id,
            reference_type="BOOKING",
        )
    if earning is not None and locked_booking.technician_id:
        create_notification(
            user=locked_booking.technician.user,
            title="Earning Recorded",
            body=(
                f"Gross NPR {earning.gross_amount}, {earning.commission_rate_percent}% commission NPR {earning.commission_amount}, "
                f"net earning NPR {earning.net_earning} for {locked_booking.service.name} (Mon–Sun weekly cycle)."
            ),
            notification_type=NotificationType.EARNING_CREATED,
            reference_id=locked_booking.id,
            reference_type="BOOKING",
        )

    return payment, locked_booking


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

    locked_booking = Booking.objects.select_for_update().get(pk=booking.pk)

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
        existing_payment.is_demo = False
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
            is_demo=False,
            transaction_reference=transaction_reference.strip(),
            idempotency_key=cleaned_key,
            notes=notes.strip(),
            confirmed_by=admin_user,
            paid_at=now,
        )

    old_status = locked_booking.status
    if locked_booking.status in {BookingStatus.WORK_SUBMITTED, BookingStatus.AWAITING_PAYMENT}:
        locked_booking.status = BookingStatus.COMPLETED
        if locked_booking.customer_confirmed_at is None:
            locked_booking.customer_confirmed_at = now
        locked_booking.save(update_fields=["status", "customer_confirmed_at", "updated_at"])

    record_booking_activity(
        booking=locked_booking,
        actor=admin_user,
        action="PAYMENT_CONFIRMED",
        from_status=old_status,
        to_status=locked_booking.status,
        note=f"Confirmed CASH payment of NPR {payment.amount}.",
    )

    create_earning_for_paid_booking(
        booking=locked_booking,
        payment=payment,
        actor=admin_user,
    )

    recipients = [locked_booking.customer]
    if locked_booking.technician_id:
        recipients.append(locked_booking.technician.user)
    for recipient in recipients:
        create_notification(
            user=recipient,
            title="Payment Confirmed",
            body=f"Payment of NPR {payment.amount} for booking {locked_booking.service.name} has been confirmed.",
            notification_type=NotificationType.PAYMENT_CONFIRMED,
            reference_id=locked_booking.id,
            reference_type="BOOKING",
        )

    return payment, True


def _monday_sunday_bounds(local_date: date) -> tuple[date, date]:
    week_start = local_date - timedelta(days=local_date.weekday())
    week_end = week_start + timedelta(days=6)
    return week_start, week_end


@transaction.atomic
def create_earning_for_paid_booking(*, booking: Booking, payment: Payment, actor=None) -> TechnicianEarning | None:
    """
    Create an idempotent TechnicianEarning record using the Admin-configured
    commission rate (default 5%) and configurable commission basis.
    """
    if not booking.technician_id or payment.status != PaymentStatus.PAID:
        return None

    existing = TechnicianEarning.objects.filter(booking=booking).first()
    if existing:
        return existing

    cfg = get_platform_configuration()
    rate = Decimal(cfg.commission_rate_percent)
    basis = cfg.commission_basis or CommissionBasis.FULL_AMOUNT
    gross = Decimal(payment.amount)

    if basis == CommissionBasis.LABOUR_ONLY:
        approved_quote = booking.quotations.filter(status="APPROVED").order_by("-version").first()
        if approved_quote and Decimal(approved_quote.labour_cost) > Decimal("0.00"):
            eligible = min(Decimal(approved_quote.labour_cost), gross)
        else:
            eligible = gross
    else:
        eligible = gross

    commission = (eligible * rate / Decimal("100.00")).quantize(Decimal("0.01"))
    net_earning = (gross - commission).quantize(Decimal("0.01"))

    paid_local = timezone.localtime(payment.paid_at or timezone.now()).date()
    week_start, week_end = _monday_sunday_bounds(paid_local)

    earning_status = (
        EarningStatus.ON_HOLD
        if booking.status == BookingStatus.DISPUTED
        else EarningStatus.AVAILABLE
    )
    earning = TechnicianEarning.objects.create(
        booking=booking,
        payment=payment,
        technician=booking.technician,
        currency=payment.currency or "NPR",
        gross_amount=gross,
        commission_eligible_amount=eligible,
        commission_rate_percent=rate,
        commission_basis=basis,
        commission_amount=commission,
        net_earning=net_earning,
        status=earning_status,
        earned_date=paid_local,
        week_start_date=week_start,
        week_end_date=week_end,
    )
    record_booking_activity(
        booking=booking,
        actor=actor,
        action="EARNING_CREATED",
        from_status=booking.status,
        to_status=booking.status,
        note=(
            f"Recorded technician earning NPR {earning.net_earning} "
            f"(gross {earning.gross_amount}, {earning.commission_rate_percent}% commission NPR {earning.commission_amount} [{earning.commission_basis}])."
        ),
    )
    return earning


@transaction.atomic
def refund_payment(
    *,
    booking: Booking,
    admin_user,
    reason: str,
    refund_reference: str = "",
) -> PaymentRefund:
    """Admin-only refund recording separating customer reversals and technician earning reversals."""
    if not (admin_user.is_staff or admin_user.role == UserRole.ADMIN):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only administrators can process refunds.",
            status_code=status.HTTP_403_FORBIDDEN,
        )
    cleaned_reason = reason.strip()
    if not cleaned_reason:
        raise ServiceError(
            code="REASON_REQUIRED",
            message="A reason is required to record a refund.",
            field="reason",
        )

    locked_booking = Booking.objects.select_for_update().get(pk=booking.pk)
    payment = Payment.objects.select_for_update().filter(booking=locked_booking).first()
    if not payment or payment.status != PaymentStatus.PAID:
        raise ServiceError(
            code="PAYMENT_NOT_REFUNDABLE",
            message="Only paid transactions can be refunded.",
        )

    now = timezone.now()
    refund = PaymentRefund.objects.create(
        booking=locked_booking,
        payment=payment,
        amount=payment.amount,
        currency=payment.currency,
        reason=cleaned_reason,
        status="PROCESSED",
        refund_reference=refund_reference.strip() or f"REFUND-{payment.transaction_reference or payment.id}",
        processed_by=admin_user,
        processed_at=now,
    )
    payment.status = PaymentStatus.REFUNDED
    payment.save(update_fields=["status", "updated_at"])

    old_status = locked_booking.status
    if locked_booking.status != BookingStatus.CANCELLED:
        locked_booking.status = BookingStatus.REFUND_REQUIRED
        locked_booking.save(update_fields=["status", "updated_at"])

    earning = TechnicianEarning.objects.select_for_update().filter(booking=locked_booking).first()
    if earning:
        if earning.status in {EarningStatus.PENDING, EarningStatus.AVAILABLE, EarningStatus.ON_HOLD}:
            earning.status = EarningStatus.REVERSED
            earning.reversal_reason = cleaned_reason
            earning.save(update_fields=["status", "reversal_reason", "updated_at"])
        elif earning.status == EarningStatus.INCLUDED_IN_PAYOUT:
            # Remove from active pending payout item and reverse
            TechnicianPayoutItem.objects.filter(
                earning=earning, is_active=True, payout__status=PayoutStatus.PENDING
            ).update(is_active=False)
            earning.status = EarningStatus.REVERSED
            earning.reversal_reason = cleaned_reason
            earning.save(update_fields=["status", "reversal_reason", "updated_at"])

    record_booking_activity(
        booking=locked_booking,
        actor=admin_user,
        action="PAYMENT_REFUNDED",
        from_status=old_status,
        to_status=locked_booking.status,
        note=f"Refunded NPR {refund.amount} ({refund.refund_reference}): {cleaned_reason}",
    )
    create_notification(
        user=locked_booking.customer,
        title="Payment Refunded",
        body=f"Refund of NPR {refund.amount} recorded for {locked_booking.service.name}.",
        notification_type=NotificationType.PAYMENT_REFUNDED,
        reference_id=locked_booking.id,
        reference_type="BOOKING",
    )
    return refund


@transaction.atomic
def upsert_payout_method(*, technician_profile, data: dict) -> TechnicianPayoutMethod:
    """Create or update a technician's preferred Bank Transfer or eSewa/Khalti payout method."""
    is_default = data.get("is_default", True)
    if is_default:
        TechnicianPayoutMethod.objects.filter(technician=technician_profile, is_default=True).update(
            is_default=False
        )
    method = TechnicianPayoutMethod.objects.create(
        technician=technician_profile,
        method_type=data["method_type"],
        account_holder_name=data["account_holder_name"].strip(),
        bank_name=(data.get("bank_name") or "").strip(),
        branch_name=(data.get("branch_name") or "").strip(),
        account_number=(data.get("account_number") or "").strip(),
        wallet_number=(data.get("wallet_number") or "").strip(),
        is_default=is_default,
        is_active=True,
    )
    return method


@transaction.atomic
def generate_weekly_payouts(
    *,
    admin_user,
    period_end_date: date | None = None,
    include_current_week: bool = False,
) -> list[TechnicianPayout]:
    """
    Generate Monday weekly payout batches for all AVAILABLE technician earnings
    within the closed Monday–Sunday cycle (Nepal time).
    """
    if not (admin_user.is_staff or admin_user.role == UserRole.ADMIN):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only administrators can generate weekly payouts.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    local_today = timezone.localtime(timezone.now()).date()
    if period_end_date is not None:
        cutoff_end = period_end_date
    elif include_current_week:
        _, cutoff_end = _monday_sunday_bounds(local_today)
    else:
        # Most recent completed Sunday prior to current Monday
        current_monday, _ = _monday_sunday_bounds(local_today)
        cutoff_end = current_monday - timedelta(days=1)

    eligible_earnings = list(
        TechnicianEarning.objects.select_for_update()
        .select_related("technician__user")
        .filter(
            status=EarningStatus.AVAILABLE,
            week_end_date__lte=cutoff_end,
        )
        .order_by("technician_id", "week_start_date", "created_at")
    )

    by_tech: dict = {}
    for earning in eligible_earnings:
        # Double-safety guard against duplicate active payout item
        if TechnicianPayoutItem.objects.filter(earning=earning, is_active=True).exists():
            continue
        by_tech.setdefault(earning.technician_id, []).append(earning)

    created_payouts = []
    for tech_id, tech_earnings in by_tech.items():
        if not tech_earnings:
            continue
        tech = tech_earnings[0].technician
        preferred = (
            TechnicianPayoutMethod.objects.filter(technician=tech, is_active=True)
            .order_by("-is_default", "-updated_at")
            .first()
        )
        method_snapshot = preferred.masked_summary() if preferred else {"method_type": "UNSPECIFIED"}

        period_start = min(e.week_start_date for e in tech_earnings)
        period_end = max(e.week_end_date for e in tech_earnings)
        gross = sum((e.gross_amount for e in tech_earnings), Decimal("0.00"))
        comm = sum((e.commission_amount for e in tech_earnings), Decimal("0.00"))
        net = sum((e.net_earning for e in tech_earnings), Decimal("0.00"))

        payout = TechnicianPayout.objects.create(
            technician=tech,
            payout_method=preferred,
            method_snapshot=method_snapshot,
            period_start=period_start,
            period_end=period_end,
            currency="NPR",
            gross_earnings=gross,
            commission_total=comm,
            adjustments_amount=Decimal("0.00"),
            net_payable_amount=net,
            status=PayoutStatus.PENDING,
            processed_by=admin_user,
        )
        for earning in tech_earnings:
            TechnicianPayoutItem.objects.create(payout=payout, earning=earning, is_active=True)
            earning.status = EarningStatus.INCLUDED_IN_PAYOUT
            earning.save(update_fields=["status", "updated_at"])

        create_notification(
            user=tech.user,
            title="Weekly Payout Prepared",
            body=f"Weekly payout batch ({period_start} to {period_end}) for NPR {payout.net_payable_amount} is pending settlement.",
            notification_type=NotificationType.PAYOUT_PROCESSED,
            reference_id=payout.id,
            reference_type="PAYOUT",
        )
        created_payouts.append(payout)

    return created_payouts


@transaction.atomic
def mark_payout_processing(*, payout: TechnicianPayout, admin_user, notes: str = "") -> TechnicianPayout:
    if not (admin_user.is_staff or admin_user.role == UserRole.ADMIN):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only administrators can authorize or process payouts.",
            status_code=status.HTTP_403_FORBIDDEN,
        )
    locked = TechnicianPayout.objects.select_for_update().get(pk=payout.pk)
    if locked.status not in {PayoutStatus.PENDING, PayoutStatus.FAILED}:
        raise ServiceError(
            code="INVALID_PAYOUT_STATE",
            message=f"Cannot start processing payout in {locked.status} status.",
        )

    # If retrying after a previous FAILED payout, re-attach AVAILABLE earnings belonging to it if needed
    if locked.status == PayoutStatus.FAILED:
        for item in locked.items.select_related("earning").all():
            earning = item.earning
            if not item.is_active and earning.status == EarningStatus.AVAILABLE:
                if TechnicianPayoutItem.objects.filter(earning=earning, is_active=True).exists():
                    raise ServiceError(
                        code="EARNING_ALREADY_PAID_OR_BATCHED",
                        message="An underlying earning is already included in another payout batch.",
                    )
                item.is_active = True
                item.save(update_fields=["is_active", "updated_at"])
                earning.status = EarningStatus.INCLUDED_IN_PAYOUT
                earning.save(update_fields=["status", "updated_at"])

    locked.status = PayoutStatus.PROCESSING
    locked.failure_reason = ""
    locked.processed_by = admin_user
    locked.processed_at = timezone.now()
    if notes.strip():
        locked.notes = notes.strip()
    locked.save()
    return locked


@transaction.atomic
def authorize_mark_payout_paid(
    *,
    payout: TechnicianPayout,
    admin_user,
    transaction_reference: str,
    notes: str = "",
) -> TechnicianPayout:
    """Admin-only verification & confirmation of completed Monday payout transfer."""
    if not (admin_user.is_staff or admin_user.role == UserRole.ADMIN):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only administrators can mark payouts as PAID.",
            status_code=status.HTTP_403_FORBIDDEN,
        )
    cleaned_ref = transaction_reference.strip()
    if not cleaned_ref:
        raise ServiceError(
            code="TRANSACTION_REFERENCE_REQUIRED",
            message="A bank or wallet transaction reference is required to mark a payout as PAID.",
            field="transaction_reference",
        )

    locked = TechnicianPayout.objects.select_for_update().select_related("technician__user").get(pk=payout.pk)
    if locked.status == PayoutStatus.PAID:
        if locked.transaction_reference == cleaned_ref:
            return locked
        raise ServiceError(
            code="PAYOUT_ALREADY_PAID",
            message="This payout has already been marked PAID.",
        )
    if locked.status not in {PayoutStatus.PENDING, PayoutStatus.PROCESSING}:
        raise ServiceError(
            code="INVALID_PAYOUT_STATE",
            message=f"Only PENDING or PROCESSING payouts can be marked PAID (current: {locked.status}).",
        )

    now = timezone.now()
    locked.status = PayoutStatus.PAID
    locked.transaction_reference = cleaned_ref
    if notes.strip():
        locked.notes = notes.strip()
    locked.processed_by = admin_user
    locked.processed_at = locked.processed_at or now
    locked.paid_at = now
    locked.save()

    for item in locked.items.select_related("earning").filter(is_active=True):
        item.earning.status = EarningStatus.PAID
        item.earning.save(update_fields=["status", "updated_at"])

    create_notification(
        user=locked.technician.user,
        title="Weekly Payout Sent",
        body=f"Payout of NPR {locked.net_payable_amount} has been paid (Ref: {cleaned_ref}).",
        notification_type=NotificationType.PAYOUT_PROCESSED,
        reference_id=locked.id,
        reference_type="PAYOUT",
    )
    return locked


@transaction.atomic
def mark_payout_failed(*, payout: TechnicianPayout, admin_user, failure_reason: str) -> TechnicianPayout:
    """Record a failed transfer without duplicating or losing underlying earnings."""
    if not (admin_user.is_staff or admin_user.role == UserRole.ADMIN):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only administrators can update payout status.",
            status_code=status.HTTP_403_FORBIDDEN,
        )
    cleaned_reason = failure_reason.strip()
    if not cleaned_reason:
        raise ServiceError(
            code="REASON_REQUIRED",
            message="Provide a failure reason.",
            field="failure_reason",
        )

    locked = TechnicianPayout.objects.select_for_update().select_related("technician__user").get(pk=payout.pk)
    if locked.status == PayoutStatus.PAID:
        raise ServiceError(
            code="PAYOUT_ALREADY_PAID",
            message="Paid payouts cannot be marked FAILED.",
        )

    locked.status = PayoutStatus.FAILED
    locked.failure_reason = cleaned_reason
    locked.processed_by = admin_user
    locked.processed_at = timezone.now()
    locked.save(update_fields=["status", "failure_reason", "processed_by", "processed_at", "updated_at"])

    # Release active items back to AVAILABLE so payable amounts stay outstanding for retry
    for item in locked.items.select_related("earning").filter(is_active=True):
        item.is_active = False
        item.save(update_fields=["is_active", "updated_at"])
        if item.earning.status == EarningStatus.INCLUDED_IN_PAYOUT:
            item.earning.status = EarningStatus.AVAILABLE
            item.earning.save(update_fields=["status", "updated_at"])

    create_notification(
        user=locked.technician.user,
        title="Payout Transfer Failed",
        body=f"Your payout of NPR {locked.net_payable_amount} failed ({cleaned_reason}). Balance remains available for retry.",
        notification_type=NotificationType.PAYOUT_PROCESSED,
        reference_id=locked.id,
        reference_type="PAYOUT",
    )
    return locked


def get_technician_earnings_summary(technician_profile) -> dict:
    earnings = TechnicianEarning.objects.filter(technician=technician_profile)
    payouts = TechnicianPayout.objects.filter(technician=technician_profile)

    def _sum_earnings(qs, field="net_earning"):
        return str((qs.aggregate(total=Sum(field))["total"] or Decimal("0.00")).quantize(Decimal("0.01")))

    return {
        "total_gross_earnings_npr": _sum_earnings(earnings.exclude(status=EarningStatus.REVERSED), "gross_amount"),
        "total_commission_npr": _sum_earnings(earnings.exclude(status=EarningStatus.REVERSED), "commission_amount"),
        "total_net_earnings_npr": _sum_earnings(earnings.exclude(status=EarningStatus.REVERSED), "net_earning"),
        "pending_earnings_npr": _sum_earnings(earnings.filter(status__in=[EarningStatus.PENDING, EarningStatus.ON_HOLD])),
        "available_earnings_npr": _sum_earnings(earnings.filter(status=EarningStatus.AVAILABLE)),
        "included_in_payout_npr": _sum_earnings(earnings.filter(status=EarningStatus.INCLUDED_IN_PAYOUT)),
        "total_paid_out_npr": str(
            (payouts.filter(status=PayoutStatus.PAID).aggregate(total=Sum("net_payable_amount"))["total"] or Decimal("0.00")).quantize(Decimal("0.01"))
        ),
        "payout_count": payouts.count(),
    }


def get_admin_financial_summary() -> dict:
    paid_payments = Payment.objects.filter(status=PaymentStatus.PAID)
    refunds = PaymentRefund.objects.filter(status="PROCESSED")
    earnings = TechnicianEarning.objects.all()
    payouts = TechnicianPayout.objects.all()

    def _sum(qs, field):
        return str((qs.aggregate(total=Sum(field))["total"] or Decimal("0.00")).quantize(Decimal("0.01")))

    return {
        "total_customer_payments_npr": _sum(paid_payments, "amount"),
        "total_refunds_npr": _sum(refunds, "amount"),
        "total_eligible_revenue_npr": _sum(earnings.exclude(status=EarningStatus.REVERSED), "gross_amount"),
        "total_gharsewa_commission_npr": _sum(earnings.exclude(status=EarningStatus.REVERSED), "commission_amount"),
        "technician_gross_earnings_npr": _sum(earnings.exclude(status=EarningStatus.REVERSED), "net_earning"),
        "pending_or_held_earnings_npr": _sum(earnings.filter(status__in=[EarningStatus.PENDING, EarningStatus.ON_HOLD]), "net_earning"),
        "available_technician_balances_npr": _sum(earnings.filter(status=EarningStatus.AVAILABLE), "net_earning"),
        "payouts": {
            "pending_count": payouts.filter(status=PayoutStatus.PENDING).count(),
            "pending_npr": _sum(payouts.filter(status=PayoutStatus.PENDING), "net_payable_amount"),
            "processing_count": payouts.filter(status=PayoutStatus.PROCESSING).count(),
            "processing_npr": _sum(payouts.filter(status=PayoutStatus.PROCESSING), "net_payable_amount"),
            "paid_count": payouts.filter(status=PayoutStatus.PAID).count(),
            "paid_npr": _sum(payouts.filter(status=PayoutStatus.PAID), "net_payable_amount"),
            "failed_count": payouts.filter(status=PayoutStatus.FAILED).count(),
            "failed_npr": _sum(payouts.filter(status=PayoutStatus.FAILED), "net_payable_amount"),
        },
    }
