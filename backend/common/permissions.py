"""Backend-enforced role-based and business-model permission classes for GHARSEWA."""
from rest_framework.permissions import BasePermission

from common.business_model import is_direct_mode


class IsCustomer(BasePermission):
    """Allow access only to authenticated users with the CUSTOMER role."""

    message = "Only customers can perform this action."

    def has_permission(self, request, view):
        return bool(
            request.user
            and request.user.is_authenticated
            and request.user.is_active
            and request.user.role == "CUSTOMER"
        )


class IsTechnician(BasePermission):
    """Allow access only to authenticated users with the TECHNICIAN role."""

    message = "Only technicians can perform this action."

    def has_permission(self, request, view):
        return bool(
            request.user
            and request.user.is_authenticated
            and request.user.is_active
            and request.user.role == "TECHNICIAN"
        )


class IsVerifiedTechnician(IsTechnician):
    """Allow access only to technicians whose verification_status is VERIFIED."""

    message = "Your technician profile must be verified by an administrator first."

    def has_permission(self, request, view):
        if not super().has_permission(request, view):
            return False
        profile = getattr(request.user, "technician_profile", None)
        return bool(profile and profile.verification_status == "VERIFIED")


class IsCustomerSupport(BasePermission):
    """Allow access only to active authenticated Customer Support staff."""

    message = "Customer Support privileges are required."

    def has_permission(self, request, view):
        return bool(
            request.user
            and request.user.is_authenticated
            and request.user.is_active
            and request.user.role == "CUSTOMER_SUPPORT"
        )


class IsSupportOrAdmin(BasePermission):
    """Allow access only to active Customer Support staff or platform Administrators."""

    message = "Support or Administrator privileges are required."

    def has_permission(self, request, view):
        return bool(
            request.user
            and request.user.is_authenticated
            and request.user.is_active
            and (request.user.is_staff or request.user.role in {"ADMIN", "CUSTOMER_SUPPORT"})
        )


class IsAdminRole(BasePermission):
    """Allow access only to platform administrators (Support cannot bypass this)."""

    message = "Administrator privileges are required."

    def has_permission(self, request, view):
        return bool(
            request.user
            and request.user.is_authenticated
            and request.user.is_active
            and (request.user.is_staff or request.user.role == "ADMIN")
        )


class IsDirectMarketplaceActive(BasePermission):
    """Block Direct Marketplace public/customer discovery when Managed mode is active."""

    message = "Direct technician selection is disabled while Managed Services mode is active."

    def has_permission(self, request, view):
        return is_direct_mode()
