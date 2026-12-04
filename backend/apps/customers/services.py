"""Business logic for CustomerProfile and Address management."""
from django.db import transaction

from .models import Address, CustomerProfile


def get_or_create_customer_profile(user) -> CustomerProfile:
    profile, _ = CustomerProfile.objects.get_or_create(user=user)
    return profile


@transaction.atomic
def create_address(*, user, **data) -> Address:
    """Create a new address, ensuring at most one active default address per user."""
    has_existing = Address.objects.filter(user=user, is_active=True).exists()
    is_default = data.pop("is_default", False) or not has_existing
    if is_default:
        Address.objects.filter(user=user, is_active=True, is_default=True).update(is_default=False)

    return Address.objects.create(user=user, is_default=is_default, **data)


@transaction.atomic
def update_address(*, address: Address, **data) -> Address:
    """Update an existing address and maintain single-default consistency."""
    is_default = data.get("is_default")
    if is_default:
        Address.objects.filter(user=address.user, is_active=True, is_default=True).exclude(
            pk=address.pk
        ).update(is_default=False)

    for attr, value in data.items():
        setattr(address, attr, value)
    address.save()
    return address


@transaction.atomic
def soft_delete_address(*, address: Address) -> None:
    """Soft-delete an address so historical bookings remain intact."""
    was_default = address.is_default
    address.is_active = False
    address.is_default = False
    address.save(update_fields=["is_active", "is_default", "updated_at"])

    if was_default:
        replacement = (
            Address.objects.filter(user=address.user, is_active=True)
            .order_by("-created_at")
            .first()
        )
        if replacement:
            replacement.is_default = True
            replacement.save(update_fields=["is_default", "updated_at"])
