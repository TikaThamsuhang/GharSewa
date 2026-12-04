"""Custom Django authentication backend normalizing Nepalese phone numbers for Django Admin."""
from django.contrib.auth.backends import ModelBackend
from django.core.exceptions import ValidationError

from common.validators import normalize_nepal_phone


class NepalPhoneAuthBackend(ModelBackend):
    """Allows Django Admin and session logins to accept 10-digit or +977 Nepalese phone formats."""

    def authenticate(self, request, username=None, password=None, **kwargs):
        phone = username or kwargs.get("phone_number")
        if phone:
            try:
                phone = normalize_nepal_phone(phone)
            except ValidationError:
                return None
        return super().authenticate(request, username=phone, password=password)
