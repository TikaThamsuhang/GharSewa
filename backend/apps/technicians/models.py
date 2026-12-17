"""Models for TechnicianProfile, verification audit logs, offered services, and service areas."""
from decimal import Decimal
from django.conf import settings
from django.db import models

from apps.services.models import Service
from common.models import TimeStampedModel
from common.storage import private_file_storage, validate_id_document


class TechnicianVerificationStatus(models.TextChoices):
    PENDING_VERIFICATION = "PENDING_VERIFICATION", "Pending Verification"
    VERIFIED = "VERIFIED", "Verified"
    REJECTED = "REJECTED", "Rejected"
    SUSPENDED = "SUSPENDED", "Suspended"


class IDDocumentType(models.TextChoices):
    CITIZENSHIP = "CITIZENSHIP", "Citizenship Certificate"
    NATIONAL_ID = "NATIONAL_ID", "National ID (NID)"
    DRIVING_LICENSE = "DRIVING_LICENSE", "Driving License"


class TechnicianProfile(TimeStampedModel):
    """
    Professional profile and verification record for a technician.

    `verification_status` controls public visibility and booking eligibility.
    `is_available` is the technician's own toggle and remains independent of
    `verification_status` and `user.is_active`.
    """

    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="technician_profile",
    )
    bio = models.TextField(blank=True)
    years_experience = models.PositiveSmallIntegerField(default=0)
    verification_status = models.CharField(
        max_length=30,
        choices=TechnicianVerificationStatus.choices,
        default=TechnicianVerificationStatus.PENDING_VERIFICATION,
        db_index=True,
    )
    verification_note = models.TextField(
        blank=True,
        help_text="Reason for rejection, suspension, or verification notes.",
    )
    id_document = models.FileField(
        storage=private_file_storage,
        upload_to="technicians/id_documents/",
        validators=[validate_id_document],
        null=True,
        blank=True,
        help_text="Private citizenship/NID scan — accessible only to administrators.",
    )
    id_document_type = models.CharField(
        max_length=30,
        choices=IDDocumentType.choices,
        blank=True,
    )
    id_document_number = models.CharField(max_length=60, blank=True)
    is_available = models.BooleanField(default=True, db_index=True)
    average_rating = models.DecimalField(
        max_digits=3,
        decimal_places=2,
        default=Decimal("0.00"),
    )
    total_reviews = models.PositiveIntegerField(default=0)
    verified_at = models.DateTimeField(null=True, blank=True)
    verified_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="verified_technicians",
    )

    class Meta:
        db_table = "technician_profiles"
        ordering = ["-created_at"]

    @property
    def is_verified(self) -> bool:
        return self.verification_status == TechnicianVerificationStatus.VERIFIED

    def __str__(self) -> str:
        return f"Technician({self.user.full_name} - {self.verification_status})"


class TechnicianVerificationLog(TimeStampedModel):
    """Immutable audit log of verification submissions, approvals, rejections, and suspensions."""

    technician = models.ForeignKey(
        TechnicianProfile,
        on_delete=models.CASCADE,
        related_name="verification_logs",
    )
    actor = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        related_name="technician_verification_actions",
    )
    action = models.CharField(max_length=40)
    from_status = models.CharField(max_length=30, blank=True)
    to_status = models.CharField(max_length=30)
    reason = models.TextField(blank=True)

    class Meta:
        db_table = "technician_verification_logs"
        ordering = ["-created_at"]

    def __str__(self) -> str:
        return f"{self.technician_id}: {self.action} ({self.from_status} -> {self.to_status})"


class TechnicianService(TimeStampedModel):
    """Specific service offered by a technician with optional indicative price range."""

    technician = models.ForeignKey(
        TechnicianProfile,
        on_delete=models.CASCADE,
        related_name="services",
    )
    service = models.ForeignKey(
        Service,
        on_delete=models.PROTECT,
        related_name="technician_offerings",
    )
    description = models.TextField(blank=True)
    min_price = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True)
    max_price = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True)
    is_active = models.BooleanField(default=True, db_index=True)

    class Meta:
        db_table = "technician_services"
        ordering = ["service__name"]
        constraints = [
            models.UniqueConstraint(
                fields=["technician", "service"],
                name="unique_service_per_technician",
            )
        ]

    def __str__(self) -> str:
        return f"{self.technician.user.full_name} — {self.service.name}"


class TechnicianServiceArea(TimeStampedModel):
    """Geographic area served by a technician (initially city/district/ward in Dang)."""

    technician = models.ForeignKey(
        TechnicianProfile,
        on_delete=models.CASCADE,
        related_name="service_areas",
    )
    city = models.CharField(max_length=100, default="Ghorahi")
    district = models.CharField(max_length=100, default="Dang")
    ward_number = models.PositiveSmallIntegerField(null=True, blank=True)
    is_active = models.BooleanField(default=True, db_index=True)

    class Meta:
        db_table = "technician_service_areas"
        ordering = ["district", "city", "ward_number"]
        indexes = [
            models.Index(fields=["district", "city", "is_active"]),
        ]

    def __str__(self) -> str:
        ward = f" Ward {self.ward_number}" if self.ward_number else ""
        return f"{self.city}{ward}, {self.district}"


class DayOfWeek(models.IntegerChoices):
    MONDAY = 0, "Monday"
    TUESDAY = 1, "Tuesday"
    WEDNESDAY = 2, "Wednesday"
    THURSDAY = 3, "Thursday"
    FRIDAY = 4, "Friday"
    SATURDAY = 5, "Saturday"
    SUNDAY = 6, "Sunday"


class TechnicianWorkingSchedule(TimeStampedModel):
    """Weekly working hours per day of week for a technician."""

    technician = models.ForeignKey(
        TechnicianProfile,
        on_delete=models.CASCADE,
        related_name="working_schedules",
    )
    day_of_week = models.PositiveSmallIntegerField(choices=DayOfWeek.choices)
    is_working = models.BooleanField(default=True)
    start_time = models.TimeField(default="08:00:00")
    end_time = models.TimeField(default="18:00:00")

    class Meta:
        db_table = "technician_working_schedules"
        ordering = ["day_of_week"]
        constraints = [
            models.UniqueConstraint(
                fields=["technician", "day_of_week"],
                name="unique_schedule_day_per_technician",
            )
        ]

    def __str__(self) -> str:
        return f"{self.technician_id} day={self.day_of_week} ({self.start_time}-{self.end_time})"


class TechnicianUnavailablePeriod(TimeStampedModel):
    """Scheduled leave or unavailable block for a technician."""

    technician = models.ForeignKey(
        TechnicianProfile,
        on_delete=models.CASCADE,
        related_name="unavailable_periods",
    )
    start_datetime = models.DateTimeField()
    end_datetime = models.DateTimeField()
    reason = models.CharField(max_length=255, blank=True, default="")

    class Meta:
        db_table = "technician_unavailable_periods"
        ordering = ["-start_datetime"]
        indexes = [
            models.Index(fields=["technician", "start_datetime", "end_datetime"]),
        ]

    def __str__(self) -> str:
        return f"{self.technician_id} unavailable {self.start_datetime}..{self.end_datetime}"
