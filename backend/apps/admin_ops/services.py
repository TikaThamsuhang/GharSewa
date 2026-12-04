"""Service layer for administrative operations, statistics, moderation, and audit logging."""
from decimal import Decimal

from django.db import transaction
from django.db.models import Sum
from django.utils.text import slugify
from rest_framework import status

from apps.accounts.models import User, UserRole
from apps.bookings.models import Booking, BookingStatus
from apps.complaints.models import Complaint, ComplaintStatus
from apps.payments.models import Payment, PaymentStatus
from apps.reviews.models import Review
from apps.reviews.services import recalculate_technician_rating
from apps.services.models import Service, ServiceCategory
from apps.technicians.models import TechnicianProfile, TechnicianVerificationStatus
from common.exceptions import ServiceError
from .models import AdminAuditLog


def record_admin_audit(
    *,
    actor,
    action: str,
    target_type: str,
    target_id,
    summary: str,
    metadata: dict | None = None,
) -> AdminAuditLog:
    """Create an immutable AdminAuditLog entry."""
    return AdminAuditLog.objects.create(
        actor=actor,
        action=action,
        target_type=target_type,
        target_id=str(target_id),
        summary=summary.strip(),
        metadata=metadata or {},
    )


def get_operational_stats() -> dict:
    """Compute real-time platform KPIs for the GHARSEWA Admin Portal."""
    paid_sum = (
        Payment.objects.filter(status=PaymentStatus.PAID).aggregate(total=Sum("amount"))["total"]
        or Decimal("0.00")
    )
    active_booking_statuses = {
        BookingStatus.ACCEPTED,
        BookingStatus.INSPECTION_SCHEDULED,
        BookingStatus.INSPECTION_COMPLETED,
        BookingStatus.QUOTATION_SENT,
        BookingStatus.QUOTATION_REJECTED,
        BookingStatus.CONFIRMED,
        BookingStatus.IN_PROGRESS,
    }

    return {
        "users": {
            "total": User.objects.count(),
            "customers": User.objects.filter(role=UserRole.CUSTOMER).count(),
            "technicians": User.objects.filter(role=UserRole.TECHNICIAN).count(),
            "suspended": User.objects.filter(is_active=False).count(),
        },
        "technicians": {
            "total": TechnicianProfile.objects.count(),
            "pending_verification": TechnicianProfile.objects.filter(
                verification_status=TechnicianVerificationStatus.PENDING_VERIFICATION
            ).count(),
            "verified": TechnicianProfile.objects.filter(
                verification_status=TechnicianVerificationStatus.VERIFIED
            ).count(),
            "rejected": TechnicianProfile.objects.filter(
                verification_status=TechnicianVerificationStatus.REJECTED
            ).count(),
            "suspended": TechnicianProfile.objects.filter(
                verification_status=TechnicianVerificationStatus.SUSPENDED
            ).count(),
        },
        "bookings": {
            "total": Booking.objects.count(),
            "requested": Booking.objects.filter(status=BookingStatus.REQUESTED).count(),
            "active": Booking.objects.filter(status__in=active_booking_statuses).count(),
            "completed": Booking.objects.filter(status=BookingStatus.COMPLETED).count(),
            "disputed": Booking.objects.filter(status=BookingStatus.DISPUTED).count(),
            "cancelled": Booking.objects.filter(status=BookingStatus.CANCELLED).count(),
        },
        "complaints": {
            "total": Complaint.objects.count(),
            "open": Complaint.objects.filter(status=ComplaintStatus.OPEN).count(),
            "in_review": Complaint.objects.filter(status=ComplaintStatus.IN_REVIEW).count(),
            "resolved": Complaint.objects.filter(
                status__in={ComplaintStatus.RESOLVED, ComplaintStatus.CLOSED}
            ).count(),
        },
        "payments": {
            "paid_count": Payment.objects.filter(status=PaymentStatus.PAID).count(),
            "total_confirmed_npr": str(paid_sum.quantize(Decimal("0.01"))),
        },
    }


@transaction.atomic
def toggle_user_active(
    *,
    target_user: User,
    admin_user: User,
    is_active: bool,
    reason: str = "",
) -> User:
    """Suspend or reactivate a user account with guardrails and audit logging."""
    if target_user.id == admin_user.id:
        raise ServiceError(
            code="CANNOT_SUSPEND_SELF",
            message="You cannot suspend or deactivate your own administrator account.",
        )

    if target_user.is_superuser and not admin_user.is_superuser:
        raise ServiceError(
            code="PERMISSION_DENIED",
            message="Only a superuser can modify another superuser account.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    cleaned_reason = reason.strip()
    if not is_active and not cleaned_reason:
        raise ServiceError(
            code="REASON_REQUIRED",
            message="Please provide a reason when suspending an account.",
            field="reason",
        )

    if target_user.is_active == is_active:
        return target_user

    target_user.is_active = is_active
    target_user.save(update_fields=["is_active", "updated_at"])

    action = "REACTIVATE_USER" if is_active else "SUSPEND_USER"
    record_admin_audit(
        actor=admin_user,
        action=action,
        target_type="USER",
        target_id=target_user.id,
        summary=cleaned_reason or f"{action} for {target_user.phone_number}.",
        metadata={"phone_number": target_user.phone_number, "is_active": is_active},
    )
    return target_user


@transaction.atomic
def create_category(*, admin_user: User, name: str, description: str = "", display_order: int = 0, is_active: bool = True) -> ServiceCategory:
    cleaned_name = name.strip()
    if ServiceCategory.objects.filter(name__iexact=cleaned_name).exists():
        raise ServiceError(
            code="DUPLICATE_CATEGORY",
            message="A service category with this name already exists.",
            field="name",
        )
    slug = slugify(cleaned_name)
    if ServiceCategory.objects.filter(slug=slug).exists():
        raise ServiceError(
            code="DUPLICATE_SLUG",
            message="A service category with this slug already exists.",
            field="name",
        )

    category = ServiceCategory.objects.create(
        name=cleaned_name,
        slug=slug,
        description=description.strip(),
        display_order=display_order,
        is_active=is_active,
    )
    record_admin_audit(
        actor=admin_user,
        action="CATEGORY_CREATED",
        target_type="CATEGORY",
        target_id=category.id,
        summary=f"Created category '{category.name}'.",
    )
    return category


@transaction.atomic
def update_category(*, category: ServiceCategory, admin_user: User, **data) -> ServiceCategory:
    if "name" in data:
        cleaned_name = data["name"].strip()
        if ServiceCategory.objects.filter(name__iexact=cleaned_name).exclude(pk=category.pk).exists():
            raise ServiceError(
                code="DUPLICATE_CATEGORY",
                message="A service category with this name already exists.",
                field="name",
            )
        category.name = cleaned_name
        category.slug = slugify(cleaned_name)
    if "description" in data:
        category.description = data["description"].strip()
    if "display_order" in data:
        category.display_order = data["display_order"]
    if "is_active" in data:
        category.is_active = data["is_active"]

    category.save()
    record_admin_audit(
        actor=admin_user,
        action="CATEGORY_UPDATED",
        target_type="CATEGORY",
        target_id=category.id,
        summary=f"Updated category '{category.name}' (active={category.is_active}).",
    )
    return category


@transaction.atomic
def create_service(*, admin_user: User, category: ServiceCategory, name: str, description: str = "", is_active: bool = True) -> Service:
    cleaned_name = name.strip()
    if Service.objects.filter(category=category, name__iexact=cleaned_name).exists():
        raise ServiceError(
            code="DUPLICATE_SERVICE",
            message="A service with this name already exists in this category.",
            field="name",
        )
    slug = slugify(f"{category.slug}-{cleaned_name}")
    if Service.objects.filter(slug=slug).exists():
        raise ServiceError(
            code="DUPLICATE_SLUG",
            message="A service with this slug already exists.",
            field="name",
        )

    service = Service.objects.create(
        category=category,
        name=cleaned_name,
        slug=slug,
        description=description.strip(),
        is_active=is_active,
    )
    record_admin_audit(
        actor=admin_user,
        action="SERVICE_CREATED",
        target_type="SERVICE",
        target_id=service.id,
        summary=f"Created service '{service.name}' under '{category.name}'.",
    )
    return service


@transaction.atomic
def update_service(*, service: Service, admin_user: User, **data) -> Service:
    new_category = data.get("category", service.category)
    new_name = data.get("name", service.name).strip()

    if Service.objects.filter(category=new_category, name__iexact=new_name).exclude(pk=service.pk).exists():
        raise ServiceError(
            code="DUPLICATE_SERVICE",
            message="A service with this name already exists in this category.",
            field="name",
        )

    service.category = new_category
    service.name = new_name
    service.slug = slugify(f"{new_category.slug}-{new_name}")
    if "description" in data:
        service.description = data["description"].strip()
    if "is_active" in data:
        service.is_active = data["is_active"]

    service.save()
    record_admin_audit(
        actor=admin_user,
        action="SERVICE_UPDATED",
        target_type="SERVICE",
        target_id=service.id,
        summary=f"Updated service '{service.name}' (active={service.is_active}).",
    )
    return service


@transaction.atomic
def toggle_review_visibility(*, review: Review, admin_user: User, is_visible: bool, reason: str = "") -> Review:
    """Hide or restore a customer review and recalculate technician rating stats."""
    review.is_visible = is_visible
    review.save(update_fields=["is_visible", "updated_at"])
    recalculate_technician_rating(review.technician)

    record_admin_audit(
        actor=admin_user,
        action="REVIEW_VISIBILITY_CHANGED",
        target_type="REVIEW",
        target_id=review.id,
        summary=reason.strip() or f"Set review visibility to {is_visible}.",
        metadata={"is_visible": is_visible, "technician_id": str(review.technician_id)},
    )
    return review
