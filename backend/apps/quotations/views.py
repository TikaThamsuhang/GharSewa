"""API views for booking quotations (submission, listing, approval, rejection)."""
from django.shortcuts import get_object_or_404
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import status
from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView

from apps.bookings.models import Booking
from apps.bookings.services import _require_participant
from common.permissions import IsCustomer, IsTechnician
from common.responses import success_response
from . import services
from .models import Quotation
from .serializers import (
    QuotationCreateSerializer,
    QuotationRejectSerializer,
    QuotationSerializer,
)


class BookingQuotationListCreateView(APIView):
    """List all quotation versions for a booking or submit a new version (technician)."""

    def get_permissions(self):
        if self.request.method == "POST":
            return [IsTechnician()]
        return [IsAuthenticated()]

    @extend_schema(responses={200: QuotationSerializer(many=True)}, tags=["Quotations"])
    def get(self, request, booking_id):
        booking = get_object_or_404(Booking.objects.select_related("technician__user"), pk=booking_id)
        _require_participant(booking, request.user)
        services._sync_expired_pending_quotes(booking)
        quotations = booking.quotations.select_related("technician__user").all()
        return success_response(data=QuotationSerializer(quotations, many=True).data)

    @extend_schema(request=QuotationCreateSerializer, responses={201: QuotationSerializer}, tags=["Quotations"])
    def post(self, request, booking_id):
        booking = get_object_or_404(Booking.objects.select_related("technician__user"), pk=booking_id)
        serializer = QuotationCreateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        quotation = services.submit_quotation(
            booking=booking,
            technician_user=request.user,
            **serializer.validated_data,
        )
        return success_response(
            data=QuotationSerializer(quotation).data,
            status_code=status.HTTP_201_CREATED,
        )


class BookingQuotationDetailView(APIView):
    """Retrieve a specific quotation version for a booking."""

    permission_classes = [IsAuthenticated]

    @extend_schema(responses={200: QuotationSerializer}, tags=["Quotations"])
    def get(self, request, booking_id, pk):
        booking = get_object_or_404(Booking.objects.select_related("technician__user"), pk=booking_id)
        _require_participant(booking, request.user)
        services._sync_expired_pending_quotes(booking)
        quotation = get_object_or_404(
            Quotation.objects.select_related("technician__user"),
            pk=pk,
            booking=booking,
        )
        return success_response(data=QuotationSerializer(quotation).data)


class ApproveQuotationView(APIView):
    """Customer approves a valid pending quotation, confirming the booking."""

    permission_classes = [IsCustomer]

    @extend_schema(request=None, responses={200: QuotationSerializer}, tags=["Quotations"])
    def post(self, request, booking_id, pk):
        booking = get_object_or_404(Booking, pk=booking_id)
        quotation = get_object_or_404(
            Quotation.objects.select_related("booking", "technician__user"),
            pk=pk,
            booking=booking,
        )
        approved = services.approve_quotation(quotation=quotation, customer_user=request.user)
        return success_response(data=QuotationSerializer(approved).data)


class RejectQuotationView(APIView):
    """Customer rejects a pending quotation."""

    permission_classes = [IsCustomer]

    @extend_schema(request=QuotationRejectSerializer, responses={200: QuotationSerializer}, tags=["Quotations"])
    def post(self, request, booking_id, pk):
        booking = get_object_or_404(Booking, pk=booking_id)
        quotation = get_object_or_404(
            Quotation.objects.select_related("booking", "technician__user"),
            pk=pk,
            booking=booking,
        )
        serializer = QuotationRejectSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        rejected = services.reject_quotation(
            quotation=quotation,
            customer_user=request.user,
            reason=serializer.validated_data.get("reason", ""),
        )
        return success_response(data=QuotationSerializer(rejected).data)
