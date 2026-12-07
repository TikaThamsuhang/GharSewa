"""Business logic for versioned quotation submission, approval, rejection, and expiry."""
from decimal import Decimal

from django.db import transaction
from django.db.models import Max
from django.utils import timezone
from rest_framework import status

from apps.bookings.models import Booking, BookingStatus, BookingType
from apps.bookings.services import record_booking_activity
from apps.notifications.models import NotificationType
from apps.notifications.services import create_notification
from common.exceptions import ServiceError
from .models import Quotation, QuotationStatus


def _sync_expired_pending_quotes(booking: Booking) -> None:
    """Mark any past-due PENDING quotes on a booking as EXPIRED."""
    Quotation.objects.filter(
        booking=booking,
        status=QuotationStatus.PENDING,
        valid_until__lt=timezone.now(),
    ).update(status=QuotationStatus.EXPIRED, updated_at=timezone.now())


@transaction.atomic
def submit_quotation(
    *,
    booking: Booking,
    technician_user,
    labour_cost: Decimal = Decimal("0.00"),
    material_cost: Decimal = Decimal("0.00"),
    additional_cost: Decimal = Decimal("0.00"),
    items: list | None = None,
    description: str | None = "",
    valid_until,
) -> Quotation:
    """Submit a new or revised immutable quotation version for a booking."""
    if booking.technician.user_id != technician_user.id:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only the assigned technician can submit quotations for this booking.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    _sync_expired_pending_quotes(booking)

    has_active_pending = Quotation.objects.filter(
        booking=booking,
        status=QuotationStatus.PENDING,
    ).exists()
    if has_active_pending:
        raise ServiceError(
            code="ACTIVE_QUOTATION_EXISTS",
            message="An active pending quotation already exists for this booking.",
        )

    if booking.booking_type == BookingType.QUOTE_REQUIRED:
        allowed_statuses = {
            BookingStatus.ACCEPTED,
            BookingStatus.QUOTATION_REJECTED,
            BookingStatus.QUOTATION_SENT,  # allowed only when prior PENDING quote expired
        }
    else:
        allowed_statuses = {
            BookingStatus.INSPECTION_COMPLETED,
            BookingStatus.QUOTATION_REJECTED,
            BookingStatus.QUOTATION_SENT,
        }

    if booking.status not in allowed_statuses:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message=f"Cannot submit a quotation when booking is in {booking.status} status.",
        )

    if labour_cost < 0 or material_cost < 0 or additional_cost < 0:
        raise ServiceError(
            code="INVALID_COST",
            message="Cost breakdown values cannot be negative.",
        )

    normalized_items = []
    items_sum = Decimal("0.00")
    for raw_item in items or []:
        qty = Decimal(str(raw_item.get("quantity", 1)))
        unit_price = Decimal(str(raw_item.get("unit_price", "0.00")))
        line_total = (qty * unit_price).quantize(Decimal("0.01"))
        items_sum += line_total
        normalized_items.append(
            {
                "name": str(raw_item.get("name", "")).strip(),
                "description": str(raw_item.get("description", "") or "").strip(),
                "quantity": float(qty),
                "unit_price": f"{unit_price:.2f}",
                "total": f"{line_total:.2f}",
            }
        )

    effective_material_cost = items_sum if normalized_items and material_cost == Decimal("0.00") else material_cost
    total_amount = labour_cost + effective_material_cost + additional_cost
    if total_amount <= Decimal("0.00"):
        raise ServiceError(
            code="INVALID_TOTAL_AMOUNT",
            message="Total quotation amount must be greater than zero.",
        )

    if valid_until <= timezone.now():
        raise ServiceError(
            code="INVALID_EXPIRY",
            message="Quotation valid_until must be in the future.",
            field="valid_until",
        )

    max_version = (
        Quotation.objects.filter(booking=booking).aggregate(Max("version"))["version__max"] or 0
    )
    new_version = max_version + 1

    quotation = Quotation.objects.create(
        booking=booking,
        technician=booking.technician,
        version=new_version,
        labour_cost=labour_cost,
        material_cost=effective_material_cost,
        additional_cost=additional_cost,
        total_amount=total_amount,
        items=normalized_items,
        description=(description or "").strip(),
        valid_until=valid_until,
        status=QuotationStatus.PENDING,
    )

    old_status = booking.status
    booking.status = BookingStatus.QUOTATION_SENT
    booking.save(update_fields=["status", "updated_at"])

    record_booking_activity(
        booking=booking,
        actor=technician_user,
        action="QUOTATION_SUBMITTED",
        from_status=old_status,
        to_status=BookingStatus.QUOTATION_SENT,
        note=f"Submitted quotation v{new_version} for NPR {quotation.total_amount}.",
    )
    create_notification(
        user=booking.customer,
        title="New Quotation Received",
        body=f"Quotation v{new_version} (NPR {quotation.total_amount}) submitted for {booking.service.name}.",
        notification_type=NotificationType.QUOTATION_RECEIVED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    return quotation


def approve_quotation(*, quotation: Quotation, customer_user) -> Quotation:
    """Customer approves a valid pending quotation, confirming the booking."""
    booking = quotation.booking
    if booking.customer_id != customer_user.id:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only the customer who created this booking can approve its quotation.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    if booking.status != BookingStatus.QUOTATION_SENT:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message=f"Cannot approve quotation when booking is in {booking.status} status.",
        )

    if quotation.status != QuotationStatus.PENDING:
        raise ServiceError(
            code="QUOTATION_NOT_PENDING",
            message=f"Only pending quotations can be approved (current status: {quotation.status}).",
        )

    # Check expiry outside atomic transaction so EXPIRED state persists cleanly
    if quotation.valid_until < timezone.now():
        quotation.status = QuotationStatus.EXPIRED
        quotation.save(update_fields=["status", "updated_at"])
        raise ServiceError(
            code="QUOTATION_EXPIRED",
            message="This quotation has expired. Please request a revised quotation.",
        )

    now = timezone.now()
    with transaction.atomic():
        quotation.status = QuotationStatus.APPROVED
        quotation.customer_response_at = now
        quotation.save(update_fields=["status", "customer_response_at", "updated_at"])

        old_status = booking.status
        booking.status = BookingStatus.CONFIRMED
        booking.final_price = quotation.total_amount
        booking.confirmed_datetime = now
        booking.save(update_fields=["status", "final_price", "confirmed_datetime", "updated_at"])

        record_booking_activity(
            booking=booking,
            actor=customer_user,
            action="QUOTATION_APPROVED",
            from_status=old_status,
            to_status=BookingStatus.CONFIRMED,
            note=f"Approved quotation v{quotation.version} (NPR {quotation.total_amount}).",
        )
        create_notification(
            user=booking.technician.user,
            title="Quotation Approved",
            body=f"{customer_user.full_name} approved quotation v{quotation.version} (NPR {quotation.total_amount}).",
            notification_type=NotificationType.QUOTATION_APPROVED,
            reference_id=booking.id,
            reference_type="BOOKING",
        )

    return quotation


@transaction.atomic
def reject_quotation(*, quotation: Quotation, customer_user, reason: str = "") -> Quotation:
    """Customer rejects a pending quotation, allowing the technician to revise or cancel."""
    booking = quotation.booking
    if booking.customer_id != customer_user.id:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only the customer who created this booking can reject its quotation.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    if booking.status != BookingStatus.QUOTATION_SENT:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message=f"Cannot reject quotation when booking is in {booking.status} status.",
        )

    if quotation.status != QuotationStatus.PENDING:
        raise ServiceError(
            code="QUOTATION_NOT_PENDING",
            message=f"Only pending quotations can be rejected (current status: {quotation.status}).",
        )

    now = timezone.now()
    quotation.status = QuotationStatus.REJECTED
    quotation.rejection_reason = reason.strip()
    quotation.customer_response_at = now
    quotation.save(
        update_fields=["status", "rejection_reason", "customer_response_at", "updated_at"]
    )

    old_status = booking.status
    booking.status = BookingStatus.QUOTATION_REJECTED
    booking.save(update_fields=["status", "updated_at"])

    record_booking_activity(
        booking=booking,
        actor=customer_user,
        action="QUOTATION_REJECTED",
        from_status=old_status,
        to_status=BookingStatus.QUOTATION_REJECTED,
        note=quotation.rejection_reason or f"Rejected quotation v{quotation.version}.",
    )
    create_notification(
        user=booking.technician.user,
        title="Quotation Rejected",
        body=f"{customer_user.full_name} rejected quotation v{quotation.version}.",
        notification_type=NotificationType.QUOTATION_REJECTED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    return quotation
