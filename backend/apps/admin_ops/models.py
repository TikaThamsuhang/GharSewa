"""Models for administrative audit logging."""
from django.conf import settings
from django.db import models

from common.models import TimeStampedModel


class AdminAuditLog(TimeStampedModel):
    """Immutable audit log of administrative actions across users, catalog, and moderation."""

    actor = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        related_name="admin_audit_logs",
    )
    action = models.CharField(max_length=60, db_index=True)
    target_type = models.CharField(max_length=40, db_index=True)
    target_id = models.CharField(max_length=64)
    summary = models.TextField()
    metadata = models.JSONField(default=dict, blank=True)

    class Meta:
        db_table = "admin_audit_logs"
        ordering = ["-created_at"]
        indexes = [
            models.Index(fields=["target_type", "created_at"]),
            models.Index(fields=["actor", "created_at"]),
        ]

    def __str__(self) -> str:
        return f"{self.action} [{self.target_type}:{self.target_id}]"
