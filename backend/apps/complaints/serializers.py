"""Serializers for customer complaints."""
from rest_framework import serializers

from .models import Complaint, ComplaintStatus


class ComplaintSerializer(serializers.ModelSerializer):
    submitted_by_name = serializers.CharField(source="submitted_by.full_name", read_only=True)

    class Meta:
        model = Complaint
        fields = (
            "id",
            "booking_id",
            "submitted_by_name",
            "subject",
            "description",
            "status",
            "resolution_note",
            "resolved_at",
            "created_at",
            "updated_at",
        )
        read_only_fields = fields


class ComplaintCreateSerializer(serializers.Serializer):
    subject = serializers.CharField(max_length=200)
    description = serializers.CharField()


class ComplaintResolveSerializer(serializers.Serializer):
    status = serializers.ChoiceField(
        choices=[
            (ComplaintStatus.IN_REVIEW, "In Review"),
            (ComplaintStatus.RESOLVED, "Resolved"),
            (ComplaintStatus.CLOSED, "Closed"),
        ]
    )
    resolution_note = serializers.CharField(required=False, allow_blank=True, default="")
