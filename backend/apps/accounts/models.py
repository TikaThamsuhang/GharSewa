"""Custom User model and manager for GHARSEWA."""
from django.contrib.auth.models import AbstractBaseUser, BaseUserManager, PermissionsMixin
from django.db import models

from common.models import TimeStampedModel
from common.validators import normalize_nepal_phone, validate_nepal_phone


class UserRole(models.TextChoices):
    """Primary application roles."""

    CUSTOMER = "CUSTOMER", "Customer"
    TECHNICIAN = "TECHNICIAN", "Technician"
    CUSTOMER_SUPPORT = "CUSTOMER_SUPPORT", "Customer Support"
    ADMIN = "ADMIN", "Administrator"


class UserManager(BaseUserManager):
    """Manager for phone-first GHARSEWA User accounts."""

    def create_user(self, phone_number: str, password: str | None = None, **extra_fields):
        if not phone_number:
            raise ValueError("A Nepalese phone number is required.")

        normalized_phone = normalize_nepal_phone(phone_number)
        email = extra_fields.pop("email", None)
        if email:
            email = self.normalize_email(email)
        else:
            email = None

        user = self.model(
            phone_number=normalized_phone,
            email=email,
            **extra_fields,
        )
        if password:
            user.set_password(password)
        else:
            user.set_unusable_password()
        user.save(using=self._db)
        return user

    def create_superuser(self, phone_number: str, password: str | None = None, **extra_fields):
        extra_fields.setdefault("is_staff", True)
        extra_fields.setdefault("is_superuser", True)
        extra_fields.setdefault("is_active", True)
        extra_fields.setdefault("phone_verified", True)
        extra_fields.setdefault("role", UserRole.ADMIN)

        if extra_fields.get("is_staff") is not True:
            raise ValueError("Superuser must have is_staff=True.")
        if extra_fields.get("is_superuser") is not True:
            raise ValueError("Superuser must have is_superuser=True.")

        return self.create_user(phone_number=phone_number, password=password, **extra_fields)


class User(AbstractBaseUser, PermissionsMixin, TimeStampedModel):
    """
    Central user account model for GHARSEWA.

    Uses a Nepalese mobile number as the primary login identifier (`USERNAME_FIELD`).
    Email is optional and nullable-unique. `phone_verified` tracks OTP verification
    required before activating standard customer/technician logins, keeping `is_active`
    dedicated to administrative account standing (suspension/deactivation).
    """

    phone_number = models.CharField(
        max_length=16,
        unique=True,
        validators=[validate_nepal_phone],
        help_text="Nepalese mobile number stored in E.164 format (+97798XXXXXXXX).",
    )
    email = models.EmailField(
        unique=True,
        null=True,
        blank=True,
        help_text="Optional email address.",
    )
    first_name = models.CharField(max_length=100, blank=True)
    last_name = models.CharField(max_length=100, blank=True)
    role = models.CharField(
        max_length=20,
        choices=UserRole.choices,
        default=UserRole.CUSTOMER,
        db_index=True,
    )
    phone_verified = models.BooleanField(
        default=False,
        help_text="Indicates whether the user has verified their phone via OTP.",
    )
    is_active = models.BooleanField(
        default=True,
        help_text="Designates whether this user account is active (not suspended).",
    )
    is_staff = models.BooleanField(
        default=False,
        help_text="Designates whether the user can access the Django admin site.",
    )
    profile_photo = models.ImageField(
        upload_to="profiles/photos/",
        null=True,
        blank=True,
    )

    objects = UserManager()

    USERNAME_FIELD = "phone_number"
    REQUIRED_FIELDS = []

    class Meta:
        db_table = "users"
        ordering = ["-created_at"]
        verbose_name = "User"
        verbose_name_plural = "Users"

    def save(self, *args, **kwargs):
        if self.phone_number:
            self.phone_number = normalize_nepal_phone(self.phone_number)
        if not self.email:
            self.email = None
        super().save(*args, **kwargs)

    @property
    def full_name(self) -> str:
        name = f"{self.first_name} {self.last_name}".strip()
        return name or self.phone_number

    def __str__(self) -> str:
        return f"{self.phone_number} ({self.role})"


class OTPPurpose(models.TextChoices):
    """Supported purposes for one-time phone verification codes."""

    PHONE_VERIFICATION = "PHONE_VERIFICATION", "Phone Verification"
    PASSWORD_RESET = "PASSWORD_RESET", "Password Reset"


class PhoneOTP(TimeStampedModel):
    """Hashed, single-use, expiring OTP record for phone verification and password resets."""

    user = models.ForeignKey(
        User,
        on_delete=models.CASCADE,
        related_name="otp_codes",
    )
    purpose = models.CharField(
        max_length=30,
        choices=OTPPurpose.choices,
        default=OTPPurpose.PHONE_VERIFICATION,
    )
    code_hash = models.CharField(max_length=128)
    expires_at = models.DateTimeField()
    attempts = models.PositiveSmallIntegerField(default=0)
    max_attempts = models.PositiveSmallIntegerField(default=5)
    is_used = models.BooleanField(default=False)

    class Meta:
        db_table = "phone_otps"
        ordering = ["-created_at"]
        indexes = [
            models.Index(fields=["user", "purpose", "is_used", "created_at"]),
        ]

    def __str__(self) -> str:
        return f"OTP({self.user.phone_number}, {self.purpose}, used={self.is_used})"
