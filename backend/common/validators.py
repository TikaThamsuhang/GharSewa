"""Input validators and normalizers for GHARSEWA (Nepal-specific rules)."""
import re
from django.core.exceptions import ValidationError

NEPAL_MOBILE_REGEX = re.compile(r"^\+977(96|97|98)\d{8}$")


def normalize_nepal_phone(value: str) -> str:
    """
    Normalize a Nepalese mobile phone number to E.164 format (+977XXXXXXXXXX).

    Accepts:
    - 98XXXXXXXX / 97XXXXXXXX / 96XXXXXXXX (10 digits)
    - +97798XXXXXXXX
    - 97798XXXXXXXX
    - 0097798XXXXXXXX
    Strips spaces, hyphens, and parentheses before normalizing.
    """
    if not isinstance(value, str):
        raise ValidationError("Phone number must be a string.")

    cleaned = re.sub(r"[\s\-()]+", "", value.strip())

    if cleaned.startswith("00977"):
        cleaned = "+" + cleaned[2:]
    elif cleaned.startswith("977") and len(cleaned) == 13:
        cleaned = "+" + cleaned
    elif re.fullmatch(r"(96|97|98)\d{8}", cleaned):
        cleaned = "+977" + cleaned

    if not NEPAL_MOBILE_REGEX.match(cleaned):
        raise ValidationError(
            "Enter a valid Nepalese mobile number (e.g. 98XXXXXXXX or +97798XXXXXXXX)."
        )
    return cleaned


def validate_nepal_phone(value: str) -> None:
    """Django field validator wrapper for Nepalese mobile numbers."""
    normalize_nepal_phone(value)
