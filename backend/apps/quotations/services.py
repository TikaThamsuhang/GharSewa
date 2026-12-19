"""Business logic for versioned Price Estimates, Support review/dispatch, approvals, and change orders."""
from decimal import Decimal

from django.db import transaction
from django.db.models import Max
from django.utils import timezone
from rest_framework import status

from apps.accounts.models import UserRole
from apps.bookings.models import (
    Booking,
    BookingBusinessModel,
    BookingStatus,
    BookingType,
)
from apps.bookings.services import record_booking_activity
from apps.notifications.models import NotificationType
from apps.notifications.services import create_notification, notify_support_staff
from common.exceptions import ServiceError
from .models import ApprovalChannel, Quotation, QuotationStatus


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
    actor_user,
    labour_cost: Decimal = Decimal("0.00"),
    material_cost: Decimal = Decimal("0.00"),
    additional_cost: Decimal = Decimal("0.00"),
    additional_charge_description: str | None = "",
    items: list | None = None,
    description: str | None = "",
    terms_and_conditions: str = "",
    is_change_order: bool = False,
    send_immediately: bool = False,
    valid_until,
) -> Quotation:
    """Submit a new or revised immutable Price Estimate version or Change Order."""
    is_support = actor_user.is_staff or actor_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}
    is_assigned_tech = bool(booking.technician_id and booking.technician.user_id == actor_user.id)

    if booking.business_model == BookingBusinessModel.MANAGED:
        if not is_support and not is_assigned_tech:
            raise ServiceError(
                code="PERMISSION_DENIED",
                message="Only the assigned technician or GHARSEWA Support can create a Price Estimate.",
                status_code=status.HTTP_403_FORBIDDEN,
            )
    else:
        if not is_assigned_tech:
            raise ServiceError(
                code="PERMISSION_DENIED",
                message="Only the assigned technician can submit quotations for this booking.",
                status_code=status.HTTP_403_FORBIDDEN,
            )

    _sync_expired_pending_quotes(booking)

    if Quotation.objects.filter(booking=booking, status=QuotationStatus.PENDING).exists():
        raise ServiceError(
            code="ACTIVE_QUOTATION_EXISTS",
            message="An active pending Price Estimate already exists for this booking.",
        )

    if booking.business_model == BookingBusinessModel.MANAGED:
        if is_change_order:
            allowed_statuses = {
                BookingStatus.CONFIRMED,
                BookingStatus.IN_PROGRESS,
                BookingStatus.WORK_REJECTED,
            }
        else:
            allowed_statuses = {
                BookingStatus.TECHNICIAN_ACCEPTED,
                BookingStatus.INSPECTION_COMPLETED,
                BookingStatus.ESTIMATE_RECEIVED,
                BookingStatus.ESTIMATE_REJECTED,
                BookingStatus.QUOTATION_REJECTED,
                BookingStatus.AWAITING_CUSTOMER_APPROVAL,
            }
    else:
        if booking.booking_type == BookingType.QUOTE_REQUIRED:
            allowed_statuses = {
                BookingStatus.ACCEPTED,
                BookingStatus.QUOTATION_REJECTED,
                BookingStatus.QUOTATION_SENT,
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
            message=f"Cannot submit a Price Estimate when booking is in {booking.status} status.",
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
                "unit": str(raw_item.get("unit", "") or "").strip(),
                "unit_price": f"{unit_price:.2f}",
                "total": f"{line_total:.2f}",
            }
        )

    effective_material_cost = items_sum if normalized_items and material_cost == Decimal("0.00") else material_cost
    total_amount = labour_cost + effective_material_cost + additional_cost
    if total_amount <= Decimal("0.00"):
        raise ServiceError(
            code="INVALID_TOTAL_AMOUNT",
            message="Total estimated amount must be greater than zero.",
        )

    if valid_until <= timezone.now():
        raise ServiceError(
            code="INVALID_EXPIRY",
            message="Estimate validity must be in the future.",
            field="valid_until",
        )

    max_version = (
        Quotation.objects.filter(booking=booking).aggregate(Max("version"))["version__max"] or 0
    )
    new_version = max_version + 1

    now = timezone.now()
    if booking.business_model == BookingBusinessModel.MANAGED:
        dispatch_to_customer = bool(is_support and send_immediately)
        q_status = QuotationStatus.PENDING if dispatch_to_customer else QuotationStatus.DRAFT
    else:
        dispatch_to_customer = True
        q_status = QuotationStatus.PENDING

    quotation = Quotation.objects.create(
        booking=booking,
        technician=booking.technician,
        created_by=actor_user,
        reviewed_by_support=actor_user if dispatch_to_customer and is_support else None,
        sent_to_customer_at=now if dispatch_to_customer else None,
        is_change_order=is_change_order,
        terms_and_conditions=(terms_and_conditions or "").strip(),
        version=new_version,
        labour_cost=labour_cost,
        material_cost=effective_material_cost,
        additional_cost=additional_cost,
        additional_charge_description=(additional_charge_description or "").strip(),
        total_amount=total_amount,
        items=normalized_items,
        description=(description or "").strip(),
        valid_until=valid_until,
        status=q_status,
    )

    old_status = booking.status
    if booking.business_model == BookingBusinessModel.MANAGED:
        if dispatch_to_customer:
            target_booking_status = (
                booking.status
                if is_change_order and booking.status in {BookingStatus.CONFIRMED, BookingStatus.IN_PROGRESS}
                else BookingStatus.AWAITING_CUSTOMER_APPROVAL
            )
            if booking.status != target_booking_status:
                booking.status = target_booking_status
                booking.save(update_fields=["status", "updated_at"])
            record_booking_activity(
                booking=booking,
                actor=actor_user,
                action="CHANGE_ORDER_SENT" if is_change_order else "ESTIMATE_SENT_TO_CUSTOMER",
                from_status=old_status,
                to_status=booking.status,
                note=f"Support sent Price Estimate v{new_version} (NPR {quotation.total_amount}) to customer.",
            )
            create_notification(
                user=booking.customer,
                title="Updated Price Estimate Ready" if is_change_order else "New Price Estimate Received",
                body=f"Price Estimate v{new_version} (NPR {quotation.total_amount}) is ready for your approval.",
                notification_type=NotificationType.QUOTATION_RECEIVED,
                reference_id=booking.id,
                reference_type="BOOKING",
            )
        else:
            target_booking_status = (
                booking.status
                if is_change_order and booking.status in {BookingStatus.CONFIRMED, BookingStatus.IN_PROGRESS}
                else BookingStatus.ESTIMATE_RECEIVED
            )
            if booking.status != target_booking_status:
                booking.status = target_booking_status
                booking.save(update_fields=["status", "updated_at"])
            record_booking_activity(
                booking=booking,
                actor=actor_user,
                action="ESTIMATE_RECEIVED_BY_SUPPORT",
                from_status=old_status,
                to_status=booking.status,
                note=f"Recorded Price Estimate v{new_version} (NPR {quotation.total_amount}) for Support review.",
            )
            notify_support_staff(
                title="Price Estimate Received",
                body=f"Price Estimate v{new_version} (NPR {quotation.total_amount}) submitted for {booking.service.name}. Review & send to customer.",
                notification_type=NotificationType.QUOTATION_RECEIVED,
                reference_id=booking.id,
                reference_type="BOOKING",
                assigned_support=booking.assigned_support,
            )
    else:
        booking.status = BookingStatus.QUOTATION_SENT
        booking.save(update_fields=["status", "updated_at"])
        record_booking_activity(
            booking=booking,
            actor=actor_user,
            action="QUOTATION_SUBMITTED",
            from_status=old_status,
            to_status=BookingStatus.QUOTATION_SENT,
            note=f"Sent Price Estimate v{new_version} for NPR {quotation.total_amount}.",
        )
        create_notification(
            user=booking.customer,
            title="New Price Estimate Received",
            body=f"Price Estimate v{new_version} (NPR {quotation.total_amount}) sent for {booking.service.name}.",
            notification_type=NotificationType.QUOTATION_RECEIVED,
            reference_id=booking.id,
            reference_type="BOOKING",
        )
    return quotation


@transaction.atomic
def support_send_estimate_to_customer(*, quotation: Quotation, support_user) -> Quotation:
    """Support reviews a DRAFT Price Estimate and dispatches it to the customer."""
    if not (support_user.is_staff or support_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only Customer Support or Administrators can send estimates to customers.",
            status_code=status.HTTP_403_FORBIDDEN,
        )
    if quotation.status != QuotationStatus.DRAFT:
        raise ServiceError(
            code="QUOTATION_NOT_DRAFT",
            message=f"Only draft price estimates can be dispatched (current status: {quotation.status}).",
        )
    if quotation.valid_until <= timezone.now():
        quotation.status = QuotationStatus.EXPIRED
        quotation.save(update_fields=["status", "updated_at"])
        raise ServiceError(
            code="QUOTATION_EXPIRED",
            message="This price estimate has expired. Create a new estimate version.",
        )

    now = timezone.now()
    quotation.status = QuotationStatus.PENDING
    quotation.reviewed_by_support = support_user
    quotation.sent_to_customer_at = now
    quotation.save(update_fields=["status", "reviewed_by_support", "sent_to_customer_at", "updated_at"])

    booking = quotation.booking
    old_status = booking.status
    if not (quotation.is_change_order and booking.status in {BookingStatus.CONFIRMED, BookingStatus.IN_PROGRESS}):
        booking.status = BookingStatus.AWAITING_CUSTOMER_APPROVAL
        booking.save(update_fields=["status", "updated_at"])

    record_booking_activity(
        booking=booking,
        actor=support_user,
        action="CHANGE_ORDER_SENT" if quotation.is_change_order else "ESTIMATE_SENT_TO_CUSTOMER",
        from_status=old_status,
        to_status=booking.status,
        note=f"Support dispatched Price Estimate v{quotation.version} (NPR {quotation.total_amount}) to customer.",
    )
    create_notification(
        user=booking.customer,
        title="Updated Price Estimate Ready" if quotation.is_change_order else "Price Estimate Ready",
        body=f"Price Estimate v{quotation.version} (NPR {quotation.total_amount}) is ready for your approval.",
        notification_type=NotificationType.QUOTATION_RECEIVED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    return quotation


def approve_quotation(
    *,
    quotation: Quotation,
    actor_user,
    approval_channel: str = ApprovalChannel.APP,
    approval_note: str = "",
) -> Quotation:
    """Customer (or Support recording WhatsApp/Phone approval) approves a pending Price Estimate."""
    booking = quotation.booking
    is_support = actor_user.is_staff or actor_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}

    if booking.business_model == BookingBusinessModel.MANAGED:
        if booking.customer_id != actor_user.id and not is_support:
            raise ServiceError(
                code="PERMISSION_DENIED",
                message="Only the customer or GHARSEWA Support can record Price Estimate approval.",
                status_code=status.HTTP_403_FORBIDDEN,
            )
    else:
        if booking.customer_id != actor_user.id:
            raise ServiceError(
                code="PERMISSION_DENIED",
                message="Only the customer who created this booking can approve its quotation.",
                status_code=status.HTTP_403_FORBIDDEN,
            )

    allowed_booking_statuses = (
        {BookingStatus.AWAITING_CUSTOMER_APPROVAL, BookingStatus.CONFIRMED, BookingStatus.IN_PROGRESS}
        if booking.business_model == BookingBusinessModel.MANAGED
        else {BookingStatus.QUOTATION_SENT}
    )
    if booking.status not in allowed_booking_statuses:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message=f"Cannot approve Price Estimate when booking is in {booking.status} status.",
        )

    if quotation.status != QuotationStatus.PENDING:
        raise ServiceError(
            code="QUOTATION_NOT_PENDING",
            message=f"Only pending price estimates can be approved (current status: {quotation.status}).",
        )

    if quotation.valid_until < timezone.now():
        quotation.status = QuotationStatus.EXPIRED
        quotation.save(update_fields=["status", "updated_at"])
        raise ServiceError(
            code="QUOTATION_EXPIRED",
            message="This price estimate has expired. Please request an updated estimate.",
        )

    now = timezone.now()
    with transaction.atomic():
        quotation.status = QuotationStatus.APPROVED
        quotation.customer_response_at = now
        quotation.approved_by = actor_user
        quotation.approval_channel = approval_channel or ApprovalChannel.APP
        quotation.approval_note = (approval_note or "").strip()
        quotation.save(
            update_fields=[
                "status",
                "customer_response_at",
                "approved_by",
                "approval_channel",
                "approval_note",
                "updated_at",
            ]
        )

        old_status = booking.status
        booking.final_price = quotation.total_amount
        if booking.confirmed_datetime is None:
            booking.confirmed_datetime = now
        if not (quotation.is_change_order and booking.status == BookingStatus.IN_PROGRESS):
            booking.status = BookingStatus.CONFIRMED
        booking.save(update_fields=["status", "final_price", "confirmed_datetime", "updated_at"])

        record_booking_activity(
            booking=booking,
            actor=actor_user,
            decision_maker=booking.customer,
            recorded_by=actor_user,
            communication_channel=quotation.approval_channel,
            action="CHANGE_ORDER_APPROVED" if quotation.is_change_order else "QUOTATION_APPROVED",
            from_status=old_status,
            to_status=booking.status,
            note=f"Approved Price Estimate v{quotation.version} (NPR {quotation.total_amount}) via {quotation.approval_channel}.",
        )
        if booking.technician_id:
            create_notification(
                user=booking.technician.user,
                title="Price Estimate Approved",
                body=f"Price estimate v{quotation.version} (NPR {quotation.total_amount}) approved for {booking.service.name}.",
                notification_type=NotificationType.QUOTATION_APPROVED,
                reference_id=booking.id,
                reference_type="BOOKING",
            )
        if booking.business_model == BookingBusinessModel.MANAGED:
            notify_support_staff(
                title="Customer Approved Price Estimate",
                body=f"Estimate v{quotation.version} (NPR {quotation.total_amount}) approved via {quotation.approval_channel}. Confirm appointment with technician.",
                notification_type=NotificationType.QUOTATION_APPROVED,
                reference_id=booking.id,
                reference_type="BOOKING",
                assigned_support=booking.assigned_support,
            )

    return quotation


@transaction.atomic
def reject_quotation(
    *,
    quotation: Quotation,
    actor_user,
    reason: str = "",
    approval_channel: str = ApprovalChannel.APP,
) -> Quotation:
    """Customer (or Support recording offline rejection) declines a pending Price Estimate."""
    booking = quotation.booking
    is_support = actor_user.is_staff or actor_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}

    if booking.business_model == BookingBusinessModel.MANAGED:
        if booking.customer_id != actor_user.id and not is_support:
            raise ServiceError(
                code="PERMISSION_DENIED",
                message="Only the customer or GHARSEWA Support can decline this price estimate.",
                status_code=status.HTTP_403_FORBIDDEN,
            )
    else:
        if booking.customer_id != actor_user.id:
            raise ServiceError(
                code="PERMISSION_DENIED",
                message="Only the customer who created this booking can reject its quotation.",
                status_code=status.HTTP_403_FORBIDDEN,
            )

    allowed_booking_statuses = (
        {BookingStatus.AWAITING_CUSTOMER_APPROVAL, BookingStatus.CONFIRMED, BookingStatus.IN_PROGRESS}
        if booking.business_model == BookingBusinessModel.MANAGED
        else {BookingStatus.QUOTATION_SENT}
    )
    if booking.status not in allowed_booking_statuses:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message=f"Cannot decline price estimate when booking is in {booking.status} status.",
        )

    if quotation.status != QuotationStatus.PENDING:
        raise ServiceError(
            code="QUOTATION_NOT_PENDING",
            message=f"Only pending price estimates can be declined (current status: {quotation.status}).",
        )

    now = timezone.now()
    quotation.status = QuotationStatus.REJECTED
    quotation.rejection_reason = reason.strip()
    quotation.approval_channel = approval_channel or ApprovalChannel.APP
    quotation.customer_response_at = now
    quotation.save(
        update_fields=["status", "rejection_reason", "approval_channel", "customer_response_at", "updated_at"]
    )

    old_status = booking.status
    if booking.business_model == BookingBusinessModel.MANAGED:
        if not (quotation.is_change_order and booking.status in {BookingStatus.CONFIRMED, BookingStatus.IN_PROGRESS}):
            booking.status = BookingStatus.ESTIMATE_REJECTED
            booking.save(update_fields=["status", "updated_at"])
    else:
        booking.status = BookingStatus.QUOTATION_REJECTED
        booking.save(update_fields=["status", "updated_at"])

    record_booking_activity(
        booking=booking,
        actor=actor_user,
        decision_maker=booking.customer,
        recorded_by=actor_user,
        communication_channel=quotation.approval_channel,
        action="QUOTATION_REJECTED",
        from_status=old_status,
        to_status=booking.status,
        note=quotation.rejection_reason or f"Declined price estimate v{quotation.version} via {quotation.approval_channel}.",
    )
    if booking.technician_id:
        create_notification(
            user=booking.technician.user,
            title="Price Estimate Declined",
            body=f"Price estimate v{quotation.version} was declined. Please submit an updated price estimate.",
            notification_type=NotificationType.QUOTATION_REJECTED,
            reference_id=booking.id,
            reference_type="BOOKING",
        )
    if booking.business_model == BookingBusinessModel.MANAGED:
        notify_support_staff(
            title="Customer Declined Price Estimate",
            body=f"Estimate v{quotation.version} declined: {quotation.rejection_reason or 'No reason specified.'}",
            notification_type=NotificationType.QUOTATION_REJECTED,
            reference_id=booking.id,
            reference_type="BOOKING",
            assigned_support=booking.assigned_support,
        )
    return quotation
