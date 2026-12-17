"""API views for customer complaints and admin resolution."""
from django.shortcuts import get_object_or_404
from drf_spectacular.utils import extend_schema
from rest_framework import generics, status
from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView

from apps.accounts.models import UserRole
from apps.bookings.models import Booking
from common.exceptions import ServiceError
from common.permissions import IsAdminRole, IsCustomer, IsSupportOrAdmin
from common.responses import success_response
from . import services
from .models import Complaint
from .serializers import (
    ComplaintCreateSerializer,
    ComplaintResolveSerializer,
    ComplaintSerializer,
)


class SubmitBookingComplaintView(APIView):
    """Customer (or Support recording phone/WhatsApp feedback) submits a complaint on a booking."""

    permission_classes = [IsCustomer | IsSupportOrAdmin]

    @extend_schema(request=ComplaintCreateSerializer, responses={201: ComplaintSerializer}, tags=["Complaints"])
    def post(self, request, booking_id):
        booking = get_object_or_404(Booking, pk=booking_id)
        serializer = ComplaintCreateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        complaint = services.submit_complaint(
            booking=booking,
            customer_user=request.user,
            **serializer.validated_data,
        )
        return success_response(
            data=ComplaintSerializer(complaint).data,
            status_code=status.HTTP_201_CREATED,
        )


@extend_schema(tags=["Complaints"])
class ComplaintListView(generics.ListAPIView):
    """List own complaints (customer) or all complaints (admin)."""

    permission_classes = [IsAuthenticated]
    serializer_class = ComplaintSerializer

    def get_queryset(self):
        if getattr(self, "swagger_fake_view", False) or not self.request.user.is_authenticated:
            return Complaint.objects.none()
        user = self.request.user
        base_qs = Complaint.objects.select_related("submitted_by", "booking")
        if user.is_staff or user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}:
            return base_qs
        return base_qs.filter(submitted_by=user)


class ComplaintDetailView(APIView):
    """Retrieve a single complaint (restricted to submitter, support, or admin)."""

    permission_classes = [IsAuthenticated]

    @extend_schema(responses={200: ComplaintSerializer}, tags=["Complaints"])
    def get(self, request, pk):
        complaint = get_object_or_404(Complaint.objects.select_related("submitted_by"), pk=pk)
        if (
            not (request.user.is_staff or request.user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT})
            and complaint.submitted_by_id != request.user.id
        ):
            raise ServiceError(
                code="PERMISSION_DENIED",
                message="You do not have access to this complaint.",
                status_code=status.HTTP_403_FORBIDDEN,
            )
        return success_response(data=ComplaintSerializer(complaint).data)


class AdminResolveComplaintView(APIView):
    """Admin-only endpoint to update complaint status and record resolution note."""

    permission_classes = [IsAdminRole]

    @extend_schema(request=ComplaintResolveSerializer, responses={200: ComplaintSerializer}, tags=["Complaints Admin"])
    def post(self, request, pk):
        complaint = get_object_or_404(Complaint.objects.select_related("submitted_by"), pk=pk)
        serializer = ComplaintResolveSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        updated = services.admin_update_complaint(
            complaint=complaint,
            admin_user=request.user,
            new_status=serializer.validated_data["status"],
            resolution_note=serializer.validated_data.get("resolution_note", ""),
        )
        return success_response(data=ComplaintSerializer(updated).data)
