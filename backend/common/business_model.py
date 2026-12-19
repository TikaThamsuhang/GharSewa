"""Helpers for resolving GHARSEWA's active backend business model and commission settings."""
from decimal import Decimal
from django.conf import settings
from django.db.utils import OperationalError, ProgrammingError


def get_platform_configuration():
    """
    Return the active PlatformConfiguration record or an unsaved fallback
    populated from Django settings when running before/between DB writes.
    """
    from apps.admin_ops.models import BusinessModel, CommissionBasis, PlatformConfiguration

    default_model = getattr(settings, "ACTIVE_BUSINESS_MODEL", BusinessModel.MANAGED)
    if default_model not in {BusinessModel.MANAGED, BusinessModel.DIRECT, BusinessModel.HYBRID}:
        default_model = BusinessModel.MANAGED

    fallback = PlatformConfiguration(
        config_key="default",
        active_business_model=default_model,
        commission_rate_percent=Decimal("5.00"),
        commission_basis=CommissionBasis.FULL_AMOUNT,
        payout_day_of_week="MONDAY",
        support_phone=getattr(settings, "SUPPORT_PHONE_NUMBER", "+9779810742182"),
        support_whatsapp=getattr(settings, "SUPPORT_WHATSAPP_NUMBER", "+9779810742182"),
    )
    try:
        existing = PlatformConfiguration.objects.filter(config_key="default").first()
        return existing or fallback
    except (OperationalError, ProgrammingError):
        return fallback


def get_active_business_model() -> str:
    return get_platform_configuration().active_business_model


def is_managed_mode() -> bool:
    return get_active_business_model() == "MANAGED"


def is_direct_mode() -> bool:
    return get_active_business_model() == "DIRECT"
