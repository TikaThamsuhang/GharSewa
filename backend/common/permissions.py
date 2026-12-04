"""Backend-enforced role-based permission classes for GHARSEWA."""
from rest_framework.permissions import BasePermission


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


class IsAdminRole(BasePermission):
    """Allow access only to platform administrators."""

    message = "Administrator privileges are required."

    def has_permission(self, request, view):
        return bool(
            request.user
            and request.user.is_authenticated
            and (request.user.is_staff or request.user.role == "ADMIN")
        )
