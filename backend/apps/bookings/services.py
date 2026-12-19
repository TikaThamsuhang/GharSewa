"""Domain state machine and business logic for GHARSEWA bookings."""
from decimal import Decimal
from pathlib import Path

from django.db import transaction
from django.utils import timezone
from rest_framework import status

from apps.accounts.models import User, UserRole
from apps.customers.models import Address
from apps.notifications.models import NotificationType
from apps.notifications.services import create_notification, notify_support_staff
from apps.technicians.models import TechnicianService, TechnicianVerificationStatus
from common.business_model import get_active_business_model
from common.exceptions import ServiceError
from .models import (
    AssignmentStatus,
    AttachmentType,
    Booking,
    BookingActivityLog,
    BookingAttachment,
    BookingBusinessModel,
    BookingSourceChannel,
    BookingStatus,
    BookingTechnicianAssignment,
    BookingType,
    FulfillmentMode,
    UrgencyLevel,
)

CANCELLABLE_STATUSES = {
    BookingStatus.REQUESTED,
    BookingStatus.ACCEPTED,
    BookingStatus.TECHNICIAN_ASSIGNED,
    BookingStatus.TECHNICIAN_ACCEPTED,
    BookingStatus.TECHNICIAN_DECLINED,
    BookingStatus.INSPECTION_SCHEDULED,
    BookingStatus.INSPECTION_COMPLETED,
    BookingStatus.QUOTATION_SENT,
    BookingStatus.QUOTATION_REJECTED,
    BookingStatus.ESTIMATE_RECEIVED,
    BookingStatus.AWAITING_CUSTOMER_APPROVAL,
    BookingStatus.ESTIMATE_REJECTED,
    BookingStatus.CONFIRMED,
    BookingStatus.ON_HOLD,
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
    decision_maker=None,
    recorded_by=None,
    communication_channel: str = "",
    decision_timestamp=None,
) -> BookingActivityLog:
    """Append an immutable entry to BookingActivityLog with decision-maker vs recorder attribution."""
    return BookingActivityLog.objects.create(
        booking=booking,
        actor=actor,
        decision_maker=decision_maker or actor,
        recorded_by=recorded_by or actor,
        communication_channel=(communication_channel or "").strip().upper(),
        decision_timestamp=decision_timestamp or timezone.now(),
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
    if not booking.technician_id or booking.technician.user_id != user.id:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only the currently assigned technician can perform this action.",
            status_code=status.HTTP_403_FORBIDDEN,
        )


def _require_support_or_admin(user) -> None:
    if not (user.is_staff or user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only Customer Support or Administrators can perform this action.",
            status_code=status.HTTP_403_FORBIDDEN,
        )


def _ensure_support_ownership(booking: Booking, actor) -> None:
    """Prevent conflicting simultaneous edits when another Support officer owns a booking."""
    if actor.is_staff or actor.role == UserRole.ADMIN:
        return
    if booking.assigned_support_id is None:
        booking.assigned_support = actor
        booking.save(update_fields=["assigned_support", "updated_at"])
        return
    if booking.assigned_support_id != actor.id:
        owner_name = booking.assigned_support.full_name if booking.assigned_support else "another officer"
        raise ServiceError(
            code="SUPPORT_OWNERSHIP_CONFLICT",
            message=(
                f"This booking is currently claimed by {owner_name}. "
                "Use Take Over / Claim before modifying to avoid conflicting updates."
            ),
            status_code=status.HTTP_409_CONFLICT,
        )


@transaction.atomic
def support_claim_booking(
    *,
    booking: Booking,
    support_user,
    release: bool = False,
    takeover: bool = False,
    note: str = "",
) -> Booking:
    """Assign, take over, or release Customer Support ownership of a Managed booking."""
    _require_support_or_admin(support_user)
    locked = Booking.objects.select_for_update().get(pk=booking.pk)
    previous = locked.assigned_support

    if release:
        if (
            previous is not None
            and previous.id != support_user.id
            and not (support_user.is_staff or support_user.role == UserRole.ADMIN)
        ):
            raise ServiceError(
                code="SUPPORT_OWNERSHIP_CONFLICT",
                message="Only the assigned Support officer or Admin can release ownership.",
                status_code=status.HTTP_409_CONFLICT,
            )
        locked.assigned_support = None
        locked.save(update_fields=["assigned_support", "updated_at"])
        record_booking_activity(
            booking=locked,
            actor=support_user,
            action="SUPPORT_OWNERSHIP_RELEASED",
            from_status=locked.status,
            to_status=locked.status,
            note=note.strip() or f"Support ownership released by {support_user.full_name}.",
        )
        return locked

    if (
        previous is not None
        and previous.id != support_user.id
        and not takeover
        and not (support_user.is_staff or support_user.role == UserRole.ADMIN)
    ):
        raise ServiceError(
            code="SUPPORT_OWNERSHIP_CONFLICT",
            message=f"Already claimed by {previous.full_name}. Confirm takeover to reassign ownership.",
            status_code=status.HTTP_409_CONFLICT,
        )

    locked.assigned_support = support_user
    locked.save(update_fields=["assigned_support", "updated_at"])
    action = (
        "SUPPORT_OWNERSHIP_TRANSFERRED"
        if previous and previous.id != support_user.id
        else "SUPPORT_CLAIMED"
    )
    record_booking_activity(
        booking=locked,
        actor=support_user,
        action=action,
        from_status=locked.status,
        to_status=locked.status,
        note=note.strip() or f"Booking claimed by {support_user.full_name}.",
    )
    return locked


@transaction.atomic
def record_support_communication(
    *,
    booking: Booking,
    support_user,
    channel: str,
    party: str,
    summary: str,
    notes: str = "",
) -> BookingActivityLog:
    """Record an official GHARSEWA Support WhatsApp/Phone/Internal coordination log entry."""
    _require_support_or_admin(support_user)
    _ensure_support_ownership(booking, support_user)
    cleaned_summary = summary.strip()
    if not cleaned_summary:
        raise ServiceError(
            code="SUMMARY_REQUIRED",
            message="Provide a short summary of the communication outcome.",
            field="summary",
        )
    full_note = f"[{channel} -> {party}] {cleaned_summary}"
    if notes.strip():
        full_note = f"{full_note} — {notes.strip()}"
    return record_booking_activity(
        booking=booking,
        actor=support_user,
        decision_maker=booking.customer if party == "CUSTOMER" else (booking.technician.user if party == "TECHNICIAN" and booking.technician_id else support_user),
        recorded_by=support_user,
        communication_channel=channel,
        action="SUPPORT_COMMUNICATION_LOGGED",
        from_status=booking.status,
        to_status=booking.status,
        note=full_note,
    )


def _require_participant(booking: Booking, user) -> None:
    if user.is_staff or user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}:
        return
    is_cust = booking.customer_id == user.id
    is_assigned_tech = bool(booking.technician_id and booking.technician.user_id == user.id)
    if not is_cust and not is_assigned_tech:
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
    decision_maker=None,
    recorded_by=None,
    communication_channel: str = "",
    decision_timestamp=None,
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
        decision_maker=decision_maker,
        recorded_by=recorded_by,
        communication_channel=communication_channel,
        decision_timestamp=decision_timestamp,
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
    technician=None,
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
    location_landmark: str = "",
    location_accuracy_meters: float | None = None,
    source_channel: str = BookingSourceChannel.APP,
) -> Booking:
    """
    Create a booking request under the active backend business model.

    - In MANAGED mode: customer submits a request without picking a technician;
      request enters Customer Support's assignment queue. Supplying `technician_id`
      directly is rejected.
    - In DIRECT mode: preserves full verified technician direct selection.
    """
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

    if not service.is_active or not service.category.is_active:
        raise ServiceError(
            code="SERVICE_INACTIVE",
            message="The selected service is currently inactive.",
            field="service_id",
        )

    active_model = get_active_business_model()
    if active_model == BookingBusinessModel.MANAGED:
        if technician is not None:
            raise ServiceError(
                code="DIRECT_SELECTION_DISABLED",
                message="Direct technician selection is disabled. GHARSEWA Support assigns a verified technician for your request.",
                field="technician_id",
                status_code=status.HTTP_403_FORBIDDEN,
            )
        booking = Booking.objects.create(
            customer=customer,
            technician=None,
            service=service,
            address=address,
            booking_type=booking_type,
            business_model=BookingBusinessModel.MANAGED,
            fulfillment_mode=FulfillmentMode.MANAGED,
            source_channel=source_channel or BookingSourceChannel.APP,
            problem_name=(problem_name or "").strip(),
            description=(description or "").strip(),
            customer_notes=(customer_notes or "").strip(),
            urgency=urgency or UrgencyLevel.NORMAL,
            preferred_datetime=preferred_datetime,
            service_latitude=service_latitude,
            service_longitude=service_longitude,
            location_landmark=(location_landmark or "").strip(),
            location_accuracy_meters=location_accuracy_meters,
            status=BookingStatus.REQUESTED,
        )
        record_booking_activity(
            booking=booking,
            actor=customer,
            action="BOOKING_CREATED",
            from_status="",
            to_status=BookingStatus.REQUESTED,
            note=f"Submitted Managed {booking_type} request via app.",
        )
        create_notification(
            user=customer,
            title="Service Request Received",
            body=f"GHARSEWA Support received your {service.name} request and will coordinate with you shortly.",
            notification_type=NotificationType.BOOKING_REQUESTED,
            reference_id=booking.id,
            reference_type="BOOKING",
        )
        notify_support_staff(
            title="New Customer Service Request",
            body=f"{customer.full_name} requested {service.name} ({booking.problem_name or booking_type}).",
            notification_type=NotificationType.SUPPORT_ALERT,
            reference_id=booking.id,
            reference_type="BOOKING",
        )
        return booking

    # DIRECT Marketplace workflow (preserved)
    if technician is None:
        raise ServiceError(
            code="TECHNICIAN_REQUIRED",
            message="Please select a verified technician.",
            field="technician_id",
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
        business_model=BookingBusinessModel.DIRECT,
        fulfillment_mode=FulfillmentMode.MARKETPLACE,
        source_channel=source_channel or BookingSourceChannel.APP,
        problem_name=(problem_name or "").strip(),
        description=(description or "").strip(),
        customer_notes=(customer_notes or "").strip(),
        urgency=urgency or UrgencyLevel.NORMAL,
        preferred_datetime=preferred_datetime,
        service_latitude=service_latitude,
        service_longitude=service_longitude,
        location_landmark=(location_landmark or "").strip(),
        location_accuracy_meters=location_accuracy_meters,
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
def support_create_booking(*, support_user, data: dict) -> Booking:
    """Allow Customer Support or Admin to log a Phone/WhatsApp customer booking."""
    _require_support_or_admin(support_user)
    service = data["service"]
    if not service.is_active or not service.category.is_active:
        raise ServiceError(
            code="SERVICE_INACTIVE",
            message="The selected service is currently inactive.",
            field="service_id",
        )

    customer = data.get("customer")
    if customer is None:
        phone = (data.get("customer_phone") or "").strip()
        if not phone:
            raise ServiceError(
                code="CUSTOMER_REQUIRED",
                message="Provide either customer_id or customer_phone.",
                field="customer_phone",
            )
        customer, created = User.objects.get_or_create(
            phone_number=phone,
            defaults={
                "first_name": (data.get("customer_first_name") or "").strip() or "Customer",
                "last_name": (data.get("customer_last_name") or "").strip(),
                "role": UserRole.CUSTOMER,
                "phone_verified": True,
                "is_active": True,
            },
        )
        if not created and customer.role != UserRole.CUSTOMER:
            raise ServiceError(
                code="INVALID_CUSTOMER_ACCOUNT",
                message="That phone number belongs to a non-customer account.",
                field="customer_phone",
            )

    address = data.get("address")
    if address is None:
        street = (data.get("street_address") or "").strip()
        if not street:
            raise ServiceError(
                code="ADDRESS_REQUIRED",
                message="Provide either an address_id or street_address.",
                field="street_address",
            )
        address = Address.objects.create(
            user=customer,
            label=(data.get("address_label") or "Home").strip(),
            street_address=street,
            ward_number=data.get("ward_number"),
            city=(data.get("city") or "Ghorahi").strip(),
            district=(data.get("district") or "Dang").strip(),
            latitude=data.get("service_latitude"),
            longitude=data.get("service_longitude"),
        )
    elif address.user_id != customer.id:
        raise ServiceError(
            code="INVALID_ADDRESS",
            message="Selected address does not belong to the customer.",
            field="address_id",
        )

    booking = Booking.objects.create(
        customer=customer,
        technician=None,
        service=service,
        address=address,
        booking_type=data.get("booking_type", BookingType.QUOTE_REQUIRED),
        business_model=BookingBusinessModel.MANAGED,
        fulfillment_mode=FulfillmentMode.MANAGED,
        source_channel=data.get("source_channel", BookingSourceChannel.PHONE),
        created_by_support=support_user,
        assigned_support=support_user,
        problem_name=(data.get("problem_name") or "").strip(),
        description=(data.get("description") or "").strip(),
        customer_notes=(data.get("customer_notes") or "").strip(),
        urgency=data.get("urgency", UrgencyLevel.NORMAL),
        preferred_datetime=data.get("preferred_datetime"),
        service_latitude=data.get("service_latitude"),
        service_longitude=data.get("service_longitude"),
        location_landmark=(data.get("location_landmark") or "").strip(),
        inspection_fee=data.get("inspection_fee", Decimal("0.00")),
        status=BookingStatus.REQUESTED,
    )
    record_booking_activity(
        booking=booking,
        actor=support_user,
        action="SUPPORT_BOOKING_CREATED",
        from_status="",
        to_status=BookingStatus.REQUESTED,
        note=f"Booking logged by Support via {booking.source_channel}.",
    )
    create_notification(
        user=customer,
        title="Service Booking Registered",
        body=f"GHARSEWA Support registered your {service.name} request.",
        notification_type=NotificationType.BOOKING_REQUESTED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    return booking


@transaction.atomic
def support_update_booking(*, booking: Booking, support_user, **updates) -> Booking:
    _require_support_or_admin(support_user)
    _ensure_support_ownership(booking, support_user)
    editable_fields = {
        "booking_type",
        "problem_name",
        "description",
        "customer_notes",
        "urgency",
        "preferred_datetime",
        "service_latitude",
        "service_longitude",
        "location_landmark",
        "inspection_fee",
    }
    if booking.status in {BookingStatus.COMPLETED, BookingStatus.CANCELLED}:
        raise ServiceError(
            code="BOOKING_IMMUTABLE",
            message="Completed or cancelled bookings cannot be edited.",
        )

    changed = []
    for field in editable_fields:
        if field in updates:
            val = updates[field]
            if isinstance(val, str):
                val = val.strip()
            setattr(booking, field, val)
            changed.append(field)

    if changed:
        booking.save(update_fields=[*changed, "updated_at"])
        record_booking_activity(
            booking=booking,
            actor=support_user,
            action="SUPPORT_BOOKING_UPDATED",
            from_status=booking.status,
            to_status=booking.status,
            note=f"Support updated booking fields: {', '.join(sorted(changed))}.",
        )
    return booking


@transaction.atomic
def support_assign_technician(
    *,
    booking: Booking,
    technician,
    support_user,
    note: str = "",
    replacement_reason: str = "",
) -> Booking:
    """Assign or replace a verified eligible technician on a Managed booking."""
    _require_support_or_admin(support_user)
    _ensure_support_ownership(booking, support_user)
    if booking.business_model != BookingBusinessModel.MANAGED:
        raise ServiceError(
            code="INVALID_BUSINESS_MODEL",
            message="Support technician assignment is only used for Managed bookings.",
        )

    assignable_statuses = {
        BookingStatus.REQUESTED,
        BookingStatus.TECHNICIAN_ASSIGNED,
        BookingStatus.TECHNICIAN_ACCEPTED,
        BookingStatus.TECHNICIAN_DECLINED,
    }
    if booking.status not in assignable_statuses:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message=f"Cannot assign or replace technician when booking is in {booking.status} status.",
        )

    if (
        technician.verification_status != TechnicianVerificationStatus.VERIFIED
        or not technician.user.is_active
    ):
        raise ServiceError(
            code="TECHNICIAN_NOT_VERIFIED",
            message="Only verified, active technicians can be assigned.",
            field="technician_id",
        )

    if not TechnicianService.objects.filter(
        technician=technician,
        service=booking.service,
        is_active=True,
    ).exists():
        raise ServiceError(
            code="TECHNICIAN_SERVICE_UNAVAILABLE",
            message="Selected technician does not offer this service.",
            field="technician_id",
        )

    previous_tech = booking.technician
    is_replacement = previous_tech is not None and previous_tech.id != technician.id
    cleaned_replace_reason = replacement_reason.strip()
    if is_replacement and not cleaned_replace_reason and not note.strip():
        raise ServiceError(
            code="REASON_REQUIRED",
            message="Provide a replacement_reason when reassigning to a different technician.",
            field="replacement_reason",
        )

    # Mark any previous current assignment as REPLACED (revokes previous pro access immediately)
    BookingTechnicianAssignment.objects.filter(booking=booking, is_current=True).update(
        is_current=False,
        status=AssignmentStatus.REPLACED if is_replacement else AssignmentStatus.DECLINED,
        replacement_reason=cleaned_replace_reason or note.strip(),
        updated_at=timezone.now(),
    )

    BookingTechnicianAssignment.objects.create(
        booking=booking,
        technician=technician,
        assigned_by=support_user,
        status=AssignmentStatus.ASSIGNED,
        is_current=True,
        assignment_note=note.strip(),
    )

    old_status = booking.status
    booking.technician = technician
    booking.assigned_support = booking.assigned_support or support_user
    booking.status = BookingStatus.TECHNICIAN_ASSIGNED
    booking.save(update_fields=["technician", "assigned_support", "status", "updated_at"])

    action = "TECHNICIAN_REASSIGNED" if is_replacement else "TECHNICIAN_ASSIGNED"
    audit_note = (
        f"Reassigned technician from {previous_tech.user.full_name} to {technician.user.full_name}. Reason: {cleaned_replace_reason or note.strip()}"
        if is_replacement
        else f"Assigned technician {technician.user.full_name}. {note.strip()}".strip()
    )
    record_booking_activity(
        booking=booking,
        actor=support_user,
        action=action,
        from_status=old_status,
        to_status=BookingStatus.TECHNICIAN_ASSIGNED,
        note=audit_note,
    )

    if is_replacement and previous_tech is not None:
        create_notification(
            user=previous_tech.user,
            title="Job Assignment Reassigned",
            body=f"Your assignment for {booking.service.name} has been reassigned by GHARSEWA Support.",
            notification_type=NotificationType.TECHNICIAN_ASSIGNED,
            reference_id=booking.id,
            reference_type="BOOKING",
        )

    create_notification(
        user=technician.user,
        title="New Job Assigned",
        body=f"GHARSEWA Support assigned you a {booking.service.name} job ({booking.problem_name or booking.urgency}).",
        notification_type=NotificationType.TECHNICIAN_ASSIGNED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    create_notification(
        user=booking.customer,
        title="Technician Assigned",
        body=f"A verified GHARSEWA technician has been assigned to your {booking.service.name} request.",
        notification_type=NotificationType.TECHNICIAN_ASSIGNED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    return booking


@transaction.atomic
def accept_booking(
    *,
    booking: Booking,
    actor_user,
    note: str = "",
    channel: str = "",
    decision_timestamp=None,
) -> Booking:
    is_support = actor_user.is_staff or actor_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}
    if booking.business_model == BookingBusinessModel.MANAGED:
        if not is_support:
            _require_assigned_technician(booking, actor_user)
        elif not booking.technician_id:
            raise ServiceError(
                code="NO_TECHNICIAN_ASSIGNED",
                message="Assign a technician before recording acceptance.",
            )
        else:
            _ensure_support_ownership(booking, actor_user)
        BookingTechnicianAssignment.objects.filter(
            booking=booking, technician=booking.technician, is_current=True
        ).update(
            status=AssignmentStatus.ACCEPTED,
            responded_at=decision_timestamp or timezone.now(),
            updated_at=timezone.now(),
        )
        effective_channel = channel or ("PHONE" if is_support else "APP")
        updated = _transition(
            booking=booking,
            expected_from={BookingStatus.TECHNICIAN_ASSIGNED},
            to_status=BookingStatus.TECHNICIAN_ACCEPTED,
            actor=actor_user,
            decision_maker=booking.technician.user,
            recorded_by=actor_user,
            communication_channel=effective_channel,
            decision_timestamp=decision_timestamp,
            action="TECHNICIAN_ACCEPTED",
            note=note.strip() or f"Technician accepted assigned job via {effective_channel}.",
        )
        notify_support_staff(
            title="Technician Accepted Job",
            body=f"{booking.technician.user.full_name} accepted {booking.service.name}.",
            notification_type=NotificationType.BOOKING_ACCEPTED,
            reference_id=booking.id,
            reference_type="BOOKING",
            assigned_support=booking.assigned_support,
        )
        return updated

    # DIRECT Marketplace flow (preserved)
    _require_assigned_technician(booking, actor_user)
    updated = _transition(
        booking=booking,
        expected_from={BookingStatus.REQUESTED},
        to_status=BookingStatus.ACCEPTED,
        actor=actor_user,
        action="BOOKING_ACCEPTED",
        note=note or "Technician accepted the booking request.",
    )
    create_notification(
        user=booking.customer,
        title="Booking Accepted",
        body=f"{actor_user.full_name} accepted your {booking.service.name} request.",
        notification_type=NotificationType.BOOKING_ACCEPTED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    return updated


@transaction.atomic
def reject_booking(
    *,
    booking: Booking,
    actor_user,
    reason: str = "",
    channel: str = "",
    decision_timestamp=None,
) -> Booking:
    is_support = actor_user.is_staff or actor_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}
    if booking.business_model == BookingBusinessModel.MANAGED:
        if not is_support:
            _require_assigned_technician(booking, actor_user)
        elif not booking.technician_id:
            raise ServiceError(
                code="NO_TECHNICIAN_ASSIGNED",
                message="No technician is currently assigned to decline.",
            )
        else:
            _ensure_support_ownership(booking, actor_user)
        declined_tech = booking.technician
        BookingTechnicianAssignment.objects.filter(
            booking=booking, technician=declined_tech, is_current=True
        ).update(
            status=AssignmentStatus.DECLINED,
            is_current=False,
            decline_reason=reason.strip(),
            responded_at=decision_timestamp or timezone.now(),
            updated_at=timezone.now(),
        )
        booking.technician = None
        booking.rejection_reason = reason.strip()
        effective_channel = channel or ("PHONE" if is_support else "APP")
        updated = _transition(
            booking=booking,
            expected_from={BookingStatus.TECHNICIAN_ASSIGNED},
            to_status=BookingStatus.TECHNICIAN_DECLINED,
            actor=actor_user,
            decision_maker=declined_tech.user,
            recorded_by=actor_user,
            communication_channel=effective_channel,
            decision_timestamp=decision_timestamp,
            action="TECHNICIAN_DECLINED",
            note=booking.rejection_reason or f"{declined_tech.user.full_name} declined the job via {effective_channel}.",
            update_fields=["technician", "rejection_reason"],
        )
        notify_support_staff(
            title="Technician Declined Assignment",
            body=f"{declined_tech.user.full_name} declined {booking.service.name}. Reassignment needed.",
            notification_type=NotificationType.BOOKING_REJECTED,
            reference_id=booking.id,
            reference_type="BOOKING",
            assigned_support=booking.assigned_support,
        )
        return updated

    # DIRECT Marketplace flow (preserved)
    _require_assigned_technician(booking, actor_user)
    booking.rejection_reason = reason.strip()
    updated = _transition(
        booking=booking,
        expected_from={BookingStatus.REQUESTED},
        to_status=BookingStatus.REJECTED,
        actor=actor_user,
        action="BOOKING_REJECTED",
        note=booking.rejection_reason or "Technician rejected the booking request.",
        update_fields=["rejection_reason"],
    )
    create_notification(
        user=booking.customer,
        title="Booking Rejected",
        body=f"{actor_user.full_name} declined your {booking.service.name} request.",
        notification_type=NotificationType.BOOKING_REJECTED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    return updated


@transaction.atomic
def approve_inspection_fee(*, booking: Booking, actor_user, note: str = "") -> Booking:
    """Record explicit customer/support approval of a disclosed inspection fee prior to inspection visit."""
    is_support = actor_user.is_staff or actor_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}
    if not is_support:
        _require_customer(booking, actor_user)
    booking.inspection_fee_approved_at = timezone.now()
    booking.save(update_fields=["inspection_fee_approved_at", "updated_at"])
    record_booking_activity(
        booking=booking,
        actor=actor_user,
        action="INSPECTION_FEE_APPROVED",
        from_status=booking.status,
        to_status=booking.status,
        note=note.strip() or f"Approved inspection fee NPR {booking.inspection_fee}.",
    )
    return booking


@transaction.atomic
def schedule_inspection(
    *,
    booking: Booking,
    actor_user,
    inspection_scheduled_at,
    note: str = "",
) -> Booking:
    is_support = actor_user.is_staff or actor_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}
    if not is_support:
        _require_assigned_technician(booking, actor_user)
    elif not booking.technician_id:
        raise ServiceError(
            code="NO_TECHNICIAN_ASSIGNED",
            message="Assign an accepted technician before scheduling inspection.",
        )

    if booking.booking_type != BookingType.INSPECTION_FIRST:
        raise ServiceError(
            code="INVALID_BOOKING_TYPE",
            message="Inspection scheduling is only allowed for INSPECTION_FIRST bookings.",
        )
    if booking.inspection_fee > Decimal("0.00") and booking.inspection_fee_approved_at is None:
        raise ServiceError(
            code="INSPECTION_FEE_APPROVAL_REQUIRED",
            message=f"Customer approval is required for the disclosed NPR {booking.inspection_fee} inspection fee.",
        )

    expected = (
        {BookingStatus.TECHNICIAN_ACCEPTED}
        if booking.business_model == BookingBusinessModel.MANAGED
        else {BookingStatus.ACCEPTED}
    )
    booking.inspection_scheduled_at = inspection_scheduled_at
    updated = _transition(
        booking=booking,
        expected_from=expected,
        to_status=BookingStatus.INSPECTION_SCHEDULED,
        actor=actor_user,
        action="INSPECTION_SCHEDULED",
        note=note or f"Inspection scheduled for {inspection_scheduled_at.isoformat()}.",
        update_fields=["inspection_scheduled_at"],
    )
    create_notification(
        user=booking.customer,
        title="Inspection Scheduled",
        body=f"Site inspection scheduled for {inspection_scheduled_at.strftime('%d %b %I:%M %p')}.",
        notification_type=NotificationType.INSPECTION_SCHEDULED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    return updated


@transaction.atomic
def complete_inspection(
    *,
    booking: Booking,
    actor_user,
    inspection_notes: str = "",
) -> Booking:
    is_support = actor_user.is_staff or actor_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}
    if not is_support:
        _require_assigned_technician(booking, actor_user)
    if booking.booking_type != BookingType.INSPECTION_FIRST:
        raise ServiceError(
            code="INVALID_BOOKING_TYPE",
            message="Inspection completion is only allowed for INSPECTION_FIRST bookings.",
        )
    booking.inspection_completed_at = timezone.now()
    booking.inspection_notes = inspection_notes.strip()
    updated = _transition(
        booking=booking,
        expected_from={BookingStatus.INSPECTION_SCHEDULED},
        to_status=BookingStatus.INSPECTION_COMPLETED,
        actor=actor_user,
        action="INSPECTION_COMPLETED",
        note=booking.inspection_notes or "Completed on-site inspection.",
        update_fields=["inspection_completed_at", "inspection_notes"],
    )
    if booking.business_model == BookingBusinessModel.MANAGED:
        notify_support_staff(
            title="Inspection Completed",
            body=f"Inspection findings logged for {booking.service.name}. Ready for Price Estimate.",
            notification_type=NotificationType.INSPECTION_COMPLETED,
            reference_id=booking.id,
            reference_type="BOOKING",
            assigned_support=booking.assigned_support,
        )
    return updated


@transaction.atomic
def support_confirm_appointment(
    *,
    booking: Booking,
    support_user,
    scheduled_appointment_at,
    note: str = "",
) -> Booking:
    """Confirm coordinated appointment timestamp after Price Estimate / agreement approval."""
    _require_support_or_admin(support_user)
    _ensure_support_ownership(booking, support_user)
    if booking.status not in {BookingStatus.CONFIRMED, BookingStatus.IN_PROGRESS}:
        raise ServiceError(
            code="BOOKING_NOT_CONFIRMED",
            message="Appointment confirmation requires an approved price (CONFIRMED status).",
        )
    now = timezone.now()
    booking.scheduled_appointment_at = scheduled_appointment_at
    booking.appointment_confirmed_at = now
    booking.save(update_fields=["scheduled_appointment_at", "appointment_confirmed_at", "updated_at"])
    record_booking_activity(
        booking=booking,
        actor=support_user,
        action="APPOINTMENT_CONFIRMED",
        from_status=booking.status,
        to_status=booking.status,
        note=note.strip() or f"Confirmed service appointment for {scheduled_appointment_at.isoformat()}.",
    )
    for recipient in [booking.customer, *( [booking.technician.user] if booking.technician_id else [] )]:
        create_notification(
            user=recipient,
            title="Appointment Confirmed",
            body=f"Appointment for {booking.service.name} confirmed for {scheduled_appointment_at.strftime('%d %b %I:%M %p')}.",
            notification_type=NotificationType.APPOINTMENT_CONFIRMED,
            reference_id=booking.id,
            reference_type="BOOKING",
        )
    return booking


@transaction.atomic
def place_booking_on_hold(*, booking: Booking, support_user, reason: str) -> Booking:
    _require_support_or_admin(support_user)
    _ensure_support_ownership(booking, support_user)
    cleaned_reason = reason.strip()
    if not cleaned_reason:
        raise ServiceError(
            code="REASON_REQUIRED",
            message="Provide a reason when placing a booking on hold.",
            field="reason",
        )
    if booking.status in {BookingStatus.COMPLETED, BookingStatus.CANCELLED, BookingStatus.REJECTED, BookingStatus.ON_HOLD}:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message=f"Cannot place booking on hold from {booking.status}.",
        )
    booking.previous_status_before_hold = booking.status
    booking.on_hold_reason = cleaned_reason
    return _transition(
        booking=booking,
        expected_from={booking.status},
        to_status=BookingStatus.ON_HOLD,
        actor=support_user,
        action="BOOKING_ON_HOLD",
        note=cleaned_reason,
        update_fields=["previous_status_before_hold", "on_hold_reason"],
    )


@transaction.atomic
def resume_booking_from_hold(*, booking: Booking, support_user, note: str = "") -> Booking:
    _require_support_or_admin(support_user)
    _ensure_support_ownership(booking, support_user)
    if booking.status != BookingStatus.ON_HOLD:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message="Booking is not currently on hold.",
        )
    target = booking.previous_status_before_hold or BookingStatus.REQUESTED
    booking.on_hold_reason = ""
    booking.previous_status_before_hold = ""
    return _transition(
        booking=booking,
        expected_from={BookingStatus.ON_HOLD},
        to_status=target,
        actor=support_user,
        action="BOOKING_RESUMED",
        note=note.strip() or f"Resumed booking to {target}.",
        update_fields=["on_hold_reason", "previous_status_before_hold"],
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
def start_work(
    *,
    booking: Booking,
    technician_user,
    note: str = "",
    channel: str = "",
    decision_timestamp=None,
) -> Booking:
    is_support = technician_user.is_staff or technician_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}
    if booking.business_model == BookingBusinessModel.MANAGED and is_support:
        _ensure_support_ownership(booking, technician_user)
        if not booking.technician_id:
            raise ServiceError(
                code="NO_TECHNICIAN_ASSIGNED",
                message="Assign an eligible technician before recording work started.",
            )
        decision_maker = booking.technician.user
        effective_channel = channel or "PHONE"
    else:
        _require_assigned_technician(booking, technician_user)
        decision_maker = technician_user
        effective_channel = channel or "APP"

    updated = _transition(
        booking=booking,
        expected_from={BookingStatus.CONFIRMED, BookingStatus.WORK_REJECTED},
        to_status=BookingStatus.IN_PROGRESS,
        actor=technician_user,
        decision_maker=decision_maker,
        recorded_by=technician_user,
        communication_channel=effective_channel,
        decision_timestamp=decision_timestamp,
        action="WORK_STARTED",
        note=note.strip() or (
            f"Support recorded technician started work via {effective_channel}."
            if is_support
            else "Technician started the job."
        ),
    )
    if booking.business_model == BookingBusinessModel.MANAGED:
        create_notification(
            user=booking.customer,
            title="Work Started",
            body=f"Your GHARSEWA technician has started work on {booking.service.name}.",
            notification_type=NotificationType.WORK_STARTED,
            reference_id=booking.id,
            reference_type="BOOKING",
        )
    return updated


@transaction.atomic
def complete_work(
    *,
    booking: Booking,
    technician_user,
    note: str = "",
    channel: str = "",
    decision_timestamp=None,
) -> Booking:
    is_support = technician_user.is_staff or technician_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}
    if booking.business_model == BookingBusinessModel.MANAGED and is_support:
        _ensure_support_ownership(booking, technician_user)
        if not booking.technician_id:
            raise ServiceError(
                code="NO_TECHNICIAN_ASSIGNED",
                message="Assign an eligible technician before recording work completion.",
            )
        decision_maker = booking.technician.user
        effective_channel = channel or "WHATSAPP"
    else:
        _require_assigned_technician(booking, technician_user)
        decision_maker = technician_user
        effective_channel = channel or "APP"

    if booking.business_model == BookingBusinessModel.MANAGED:
        has_after = booking.attachments.filter(attachment_type=AttachmentType.AFTER_PHOTO).exists()
        if not has_after:
            raise ServiceError(
                code="EVIDENCE_REQUIRED",
                message="Please upload at least one After Work photo before submitting completed work.",
            )

    booking.technician_completed_at = decision_timestamp or timezone.now()
    updated = _transition(
        booking=booking,
        expected_from={BookingStatus.IN_PROGRESS, BookingStatus.WORK_REJECTED},
        to_status=BookingStatus.WORK_SUBMITTED,
        actor=technician_user,
        decision_maker=decision_maker,
        recorded_by=technician_user,
        communication_channel=effective_channel,
        decision_timestamp=decision_timestamp,
        action="WORK_COMPLETED",
        note=note.strip() or (
            f"Support recorded completed work reported by technician via {effective_channel}."
            if is_support
            else "Technician submitted completed work and photos for customer review."
        ),
        update_fields=["technician_completed_at"],
    )
    create_notification(
        user=booking.customer,
        title="Work Submitted for Review",
        body=f"Completed work for {booking.service.name} is ready for your review and online payment.",
        notification_type=NotificationType.WORK_COMPLETED,
        reference_id=booking.id,
        reference_type="BOOKING",
    )
    if booking.business_model == BookingBusinessModel.MANAGED:
        notify_support_staff(
            title="Work Submitted by Technician",
            body=f"{technician_user.full_name} submitted work evidence for {booking.service.name}.",
            notification_type=NotificationType.WORK_COMPLETED,
            reference_id=booking.id,
            reference_type="BOOKING",
            assigned_support=booking.assigned_support,
        )
    return updated


@transaction.atomic
def reject_work(*, booking: Booking, actor_user, reason: str) -> Booking:
    """Customer (or Support on customer's behalf) rejects submitted work requiring rework or mediation."""
    is_support = actor_user.is_staff or actor_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}
    if not is_support:
        _require_customer(booking, actor_user)
    cleaned_reason = reason.strip()
    if not cleaned_reason:
        raise ServiceError(
            code="REASON_REQUIRED",
            message="Please explain why the submitted work needs correction.",
            field="reason",
        )
    updated = _transition(
        booking=booking,
        expected_from={BookingStatus.WORK_SUBMITTED},
        to_status=BookingStatus.WORK_REJECTED,
        actor=actor_user,
        action="WORK_REJECTED",
        note=cleaned_reason,
    )
    if booking.technician_id:
        create_notification(
            user=booking.technician.user,
            title="Work Needs Revision",
            body=f"Submitted work for {booking.service.name} requires revision: {cleaned_reason}",
            notification_type=NotificationType.WORK_REJECTED,
            reference_id=booking.id,
            reference_type="BOOKING",
        )
    if booking.business_model == BookingBusinessModel.MANAGED:
        notify_support_staff(
            title="Customer Rejected Submitted Work",
            body=f"{booking.service.name} work rejected: {cleaned_reason}",
            notification_type=NotificationType.WORK_REJECTED,
            reference_id=booking.id,
            reference_type="BOOKING",
            assigned_support=booking.assigned_support,
        )
    return updated


@transaction.atomic
def confirm_completion(
    *,
    booking: Booking,
    customer_user,
    note: str = "",
    channel: str = "",
    decision_timestamp=None,
) -> Booking:
    is_support = customer_user.is_staff or customer_user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}
    if not is_support:
        _require_customer(booking, customer_user)
    else:
        _ensure_support_ownership(booking, customer_user)
    if booking.status != BookingStatus.WORK_SUBMITTED:
        raise ServiceError(
            code="BOOKING_INVALID_TRANSITION",
            message="Work review can only be confirmed after the technician submits completed work.",
        )
    if booking.customer_confirmed_at is not None:
        raise ServiceError(
            code="ALREADY_CONFIRMED",
            message="You have already confirmed completion of this booking.",
        )

    effective_channel = channel or ("WHATSAPP" if is_support else "APP")
    booking.customer_confirmed_at = decision_timestamp or timezone.now()
    updated = _transition(
        booking=booking,
        expected_from={BookingStatus.WORK_SUBMITTED},
        to_status=BookingStatus.AWAITING_PAYMENT,
        actor=customer_user,
        decision_maker=booking.customer,
        recorded_by=customer_user,
        communication_channel=effective_channel,
        decision_timestamp=decision_timestamp,
        action="COMPLETION_CONFIRMED",
        note=note.strip() or f"Customer confirmed completed work via {effective_channel}. Awaiting verified payment.",
        update_fields=["customer_confirmed_at"],
    )
    if booking.technician_id:
        create_notification(
            user=booking.technician.user,
            title="Work Approved – Awaiting Payment",
            body=f"{booking.customer.full_name} approved completed work for {booking.service.name}. Waiting for payment completion.",
            notification_type=NotificationType.COMPLETION_CONFIRMED,
            reference_id=booking.id,
            reference_type="BOOKING",
        )
    if booking.business_model == BookingBusinessModel.MANAGED:
        notify_support_staff(
            title="Work Approved – Awaiting Payment",
            body=f"{booking.customer.full_name} approved work for {booking.service.name} (NPR {booking.final_price}).",
            notification_type=NotificationType.COMPLETION_CONFIRMED,
            reference_id=booking.id,
            reference_type="BOOKING",
            assigned_support=booking.assigned_support,
        )
    return updated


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
        expected_from={
            BookingStatus.IN_PROGRESS,
            BookingStatus.WORK_SUBMITTED,
            BookingStatus.WORK_REJECTED,
            BookingStatus.AWAITING_PAYMENT,
            BookingStatus.COMPLETED,
        },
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
    source_channel: str = "",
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

    is_support = user.is_staff or user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}
    if attachment_type == AttachmentType.CUSTOMER_PHOTO and booking.customer_id != user.id and not is_support:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only the customer or GHARSEWA Support can upload customer problem photos.",
            status_code=status.HTTP_403_FORBIDDEN,
        )
    if (
        attachment_type in {AttachmentType.BEFORE_PHOTO, AttachmentType.AFTER_PHOTO}
        and not (booking.technician_id and booking.technician.user_id == user.id)
        and not is_support
    ):
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only the currently assigned technician or Support can upload before/after work photos.",
            status_code=status.HTTP_403_FORBIDDEN,
        )
    if is_support:
        _ensure_support_ownership(booking, user)

    if attachment_type == AttachmentType.CUSTOMER_PHOTO:
        provider_user = booking.customer
    else:
        provider_user = booking.technician.user if booking.technician_id else user
    effective_channel = (source_channel or ("WHATSAPP" if is_support else "APP")).strip().upper()

    attachment = BookingAttachment.objects.create(
        booking=booking,
        uploaded_by=user,
        provided_by=provider_user,
        source_channel=effective_channel,
        file=file,
        attachment_type=attachment_type,
        description=description.strip(),
    )
    record_booking_activity(
        booking=booking,
        actor=user,
        decision_maker=provider_user,
        recorded_by=user,
        communication_channel=effective_channel,
        action="ATTACHMENT_UPLOADED",
        from_status=booking.status,
        to_status=booking.status,
        note=(
            f"Uploaded {attachment_type} provided by {provider_user.full_name} via {effective_channel}."
            if is_support
            else f"Uploaded {attachment_type}."
        ),
    )
    return attachment
