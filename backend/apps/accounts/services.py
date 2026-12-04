"""Business logic for user registration, phone OTP verification, and JWT auth."""
from datetime import timedelta
import hashlib
import hmac
import logging
import secrets

from django.conf import settings
from django.contrib.auth.models import update_last_login
from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ImproperlyConfigured, ValidationError as DjangoValidationError
from django.db import transaction
from django.utils import timezone
from rest_framework import status
from rest_framework_simplejwt.exceptions import TokenError
from rest_framework_simplejwt.tokens import RefreshToken

from common.exceptions import ServiceError
from common.validators import normalize_nepal_phone
from .models import OTPPurpose, PhoneOTP, User, UserRole

logger = logging.getLogger(__name__)

OTP_EXPIRY_MINUTES = 10
RESEND_COOLDOWN_SECONDS = 60
ALLOWED_PUBLIC_ROLES = {UserRole.CUSTOMER, UserRole.TECHNICIAN}


def _hash_otp(code: str) -> str:
    """Create a keyed SHA-256 digest so raw OTP codes are never persisted."""
    return hmac.new(
        settings.SECRET_KEY.encode("utf-8"),
        code.encode("utf-8"),
        hashlib.sha256,
    ).hexdigest()


def _dispatch_otp(phone_number: str, code: str, purpose: str) -> None:
    """Deliver OTP via the configured backend ('console' in dev, SMS gateway in prod)."""
    backend = getattr(settings, "OTP_BACKEND", "console")
    if backend == "console":
        message = f"[GHARSEWA OTP] purpose={purpose} to={phone_number} code={code}"
        logger.info(message)
        if settings.DEBUG:
            print(message)
        return
    raise ImproperlyConfigured(f"Unsupported OTP_BACKEND: {backend}")


def _build_tokens_for_user(user: User) -> dict[str, str]:
    """Generate SimpleJWT access and refresh tokens for a user."""
    refresh = RefreshToken.for_user(user)
    refresh["role"] = user.role
    return {
        "access": str(refresh.access_token),
        "refresh": str(refresh),
    }


def issue_otp(
    *,
    user: User,
    purpose: str = OTPPurpose.PHONE_VERIFICATION,
    enforce_cooldown: bool = True,
) -> str:
    """Generate, store (hashed), and dispatch a 6-digit OTP for a user."""
    now = timezone.now()
    if enforce_cooldown:
        recent = (
            PhoneOTP.objects.filter(
                user=user,
                purpose=purpose,
                is_used=False,
                created_at__gt=now - timedelta(seconds=RESEND_COOLDOWN_SECONDS),
            )
            .order_by("-created_at")
            .first()
        )
        if recent:
            raise ServiceError(
                code="OTP_COOLDOWN",
                message=f"Please wait {RESEND_COOLDOWN_SECONDS} seconds before requesting another code.",
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            )

    # Invalidate older active codes for the same purpose so only the newest code works
    PhoneOTP.objects.filter(user=user, purpose=purpose, is_used=False).update(is_used=True)

    code = f"{secrets.randbelow(1_000_000):06d}"
    PhoneOTP.objects.create(
        user=user,
        purpose=purpose,
        code_hash=_hash_otp(code),
        expires_at=now + timedelta(minutes=OTP_EXPIRY_MINUTES),
    )
    _dispatch_otp(user.phone_number, code, purpose)
    return code


def register_user(
    *,
    phone_number: str,
    password: str,
    first_name: str = "",
    last_name: str = "",
    role: str = UserRole.CUSTOMER,
    email: str | None = None,
) -> User:
    """Register a new customer or technician and dispatch a phone verification OTP."""
    if role not in ALLOWED_PUBLIC_ROLES:
        raise ServiceError(
            code="INVALID_ROLE",
            message="Public registration is only allowed for CUSTOMER or TECHNICIAN roles.",
            field="role",
        )

    try:
        normalized_phone = normalize_nepal_phone(phone_number)
    except DjangoValidationError as exc:
        raise ServiceError(code="INVALID_PHONE", message=exc.message, field="phone_number")

    if User.objects.filter(phone_number=normalized_phone).exists():
        raise ServiceError(
            code="PHONE_ALREADY_REGISTERED",
            message="An account with this phone number already exists.",
            field="phone_number",
        )

    cleaned_email = email.strip().lower() if email and email.strip() else None
    if cleaned_email and User.objects.filter(email__iexact=cleaned_email).exists():
        raise ServiceError(
            code="EMAIL_ALREADY_REGISTERED",
            message="An account with this email address already exists.",
            field="email",
        )

    try:
        validate_password(password)
    except DjangoValidationError as exc:
        raise ServiceError(
            code="WEAK_PASSWORD",
            message=" ".join(exc.messages),
            field="password",
        )

    with transaction.atomic():
        user = User.objects.create_user(
            phone_number=normalized_phone,
            password=password,
            email=cleaned_email,
            first_name=first_name.strip(),
            last_name=last_name.strip(),
            role=role,
            phone_verified=False,
            is_active=True,
        )
        issue_otp(
            user=user,
            purpose=OTPPurpose.PHONE_VERIFICATION,
            enforce_cooldown=False,
        )

    return user


def verify_phone_otp(*, phone_number: str, code: str) -> dict:
    """Verify a user's phone OTP, activate phone_verified, and issue JWT tokens."""
    try:
        normalized_phone = normalize_nepal_phone(phone_number)
    except DjangoValidationError as exc:
        raise ServiceError(code="INVALID_PHONE", message=exc.message, field="phone_number")

    user = User.objects.filter(phone_number=normalized_phone).first()
    if not user:
        raise ServiceError(
            code="USER_NOT_FOUND",
            message="No account found with this phone number.",
            field="phone_number",
            status_code=status.HTTP_404_NOT_FOUND,
        )

    if not user.is_active:
        raise ServiceError(
            code="ACCOUNT_SUSPENDED",
            message="This account has been suspended or deactivated.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    if user.phone_verified:
        raise ServiceError(
            code="ALREADY_VERIFIED",
            message="Phone number is already verified.",
        )

    otp = (
        PhoneOTP.objects.filter(
            user=user,
            purpose=OTPPurpose.PHONE_VERIFICATION,
            is_used=False,
        )
        .order_by("-created_at")
        .first()
    )
    if not otp or otp.expires_at < timezone.now():
        raise ServiceError(
            code="OTP_EXPIRED",
            message="Verification code is missing or has expired. Please request a new one.",
            field="otp",
        )

    if otp.attempts >= otp.max_attempts:
        otp.is_used = True
        otp.save(update_fields=["is_used", "updated_at"])
        raise ServiceError(
            code="OTP_MAX_ATTEMPTS",
            message="Too many failed attempts. Please request a new verification code.",
            field="otp",
        )

    if not hmac.compare_digest(otp.code_hash, _hash_otp(code.strip())):
        otp.attempts += 1
        update_fields = ["attempts", "updated_at"]
        if otp.attempts >= otp.max_attempts:
            otp.is_used = True
            update_fields.append("is_used")
        otp.save(update_fields=update_fields)
        raise ServiceError(
            code="INVALID_OTP",
            message="Invalid verification code.",
            field="otp",
        )

    with transaction.atomic():
        otp.is_used = True
        otp.save(update_fields=["is_used", "updated_at"])
        user.phone_verified = True
        user.save(update_fields=["phone_verified", "updated_at"])

    return {
        "user": user,
        "tokens": _build_tokens_for_user(user),
    }


def resend_verification_otp(*, phone_number: str) -> None:
    """Resend a fresh phone verification OTP with cooldown enforcement."""
    try:
        normalized_phone = normalize_nepal_phone(phone_number)
    except DjangoValidationError as exc:
        raise ServiceError(code="INVALID_PHONE", message=exc.message, field="phone_number")

    user = User.objects.filter(phone_number=normalized_phone).first()
    if not user:
        raise ServiceError(
            code="USER_NOT_FOUND",
            message="No account found with this phone number.",
            field="phone_number",
            status_code=status.HTTP_404_NOT_FOUND,
        )

    if not user.is_active:
        raise ServiceError(
            code="ACCOUNT_SUSPENDED",
            message="This account has been suspended or deactivated.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    if user.phone_verified:
        raise ServiceError(
            code="ALREADY_VERIFIED",
            message="Phone number is already verified.",
        )

    issue_otp(
        user=user,
        purpose=OTPPurpose.PHONE_VERIFICATION,
        enforce_cooldown=True,
    )


def authenticate_user(*, phone_number: str, password: str) -> dict:
    """Authenticate by Nepalese phone number and password, enforcing verification and standing."""
    try:
        normalized_phone = normalize_nepal_phone(phone_number)
    except DjangoValidationError as exc:
        raise ServiceError(code="INVALID_PHONE", message=exc.message, field="phone_number")

    user = User.objects.filter(phone_number=normalized_phone).first()
    if not user or not user.check_password(password):
        raise ServiceError(
            code="INVALID_CREDENTIALS",
            message="Invalid phone number or password.",
            status_code=status.HTTP_401_UNAUTHORIZED,
        )

    if not user.is_active:
        raise ServiceError(
            code="ACCOUNT_SUSPENDED",
            message="This account has been suspended or deactivated.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    if getattr(settings, "REQUIRE_PHONE_VERIFICATION_FOR_LOGIN", True) and not user.phone_verified:
        raise ServiceError(
            code="PHONE_NOT_VERIFIED",
            message="Please verify your phone number via OTP before logging in.",
            status_code=status.HTTP_403_FORBIDDEN,
        )

    update_last_login(None, user)
    return {
        "user": user,
        "tokens": _build_tokens_for_user(user),
    }


def logout_user(*, refresh_token: str) -> None:
    """Blacklist a refresh token so it can no longer be exchanged for access tokens."""
    try:
        token = RefreshToken(refresh_token)
        token.blacklist()
    except TokenError:
        raise ServiceError(
            code="INVALID_TOKEN",
            message="Invalid or expired refresh token.",
            field="refresh",
        )


def change_user_password(*, user: User, old_password: str, new_password: str) -> None:
    """Validate old password and update to a new password passing Django validators."""
    if not user.check_password(old_password):
        raise ServiceError(
            code="INVALID_PASSWORD",
            message="Current password is incorrect.",
            field="old_password",
        )

    try:
        validate_password(new_password, user=user)
    except DjangoValidationError as exc:
        raise ServiceError(
            code="WEAK_PASSWORD",
            message=" ".join(exc.messages),
            field="new_password",
        )

    user.set_password(new_password)
    user.save(update_fields=["password", "updated_at"])
