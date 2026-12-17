"""API views for booking Price Estimates (creation, Support review/send, approval, rejection)."""
from django.shortcuts import get_object_or_404
from drf_spectacular.utils import extend_schema
from rest_framework import status
from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView

from apps.accounts.models import UserRole
from apps.bookings.models import Booking, BookingBusinessModel
from apps.bookings.services import _require_participant
from common.permissions import IsCustomer, IsSupportOrAdmin, IsTechnician
from common.responses import success_response
from . import services
from .models import Quotation, QuotationStatus
from .serializers import (
    QuotationApproveSerializer,
    QuotationCreateSerializer,
    QuotationRejectSerializer,
    QuotationSerializer,
)


class BookingQuotationListCreateView(APIView):
    """List all Price Estimate versions for a booking or submit a new version (Technician or Support)."""

    def get_permissions(self):
        if self.request.method == "POST":
            return [(IsTechnician | IsSupportOrAdmin)()]
        return [IsAuthenticated()]

    @extend_schema(responses={200: QuotationSerializer(many=True)}, tags=["Quotations"])
    def get(self, request, booking_id):
        booking = get_object_or_404(Booking.objects.select_related("technician__user"), pk=booking_id)
        _require_participant(booking, request.user)
        services._sync_expired_pending_quotes(booking)
        quotations = booking.quotations.select_related(
            "technician__user", "created_by", "reviewed_by_support", "approved_by"
        ).all()
        if (
            booking.business_model == BookingBusinessModel.MANAGED
            and request.user.role == UserRole.CUSTOMER
            and not request.user.is_staff
        ):
            # Hide Support-internal DRAFT estimates until Support dispatches them to Customer
            quotations = quotations.exclude(status=QuotationStatus.DRAFT)
        return success_response(
            data=QuotationSerializer(quotations, many=True, context={"request": request}).data
        )

    @extend_schema(request=QuotationCreateSerializer, responses={201: QuotationSerializer}, tags=["Quotations"])
    def post(self, request, booking_id):
        booking = get_object_or_404(Booking.objects.select_related("technician__user"), pk=booking_id)
        serializer = QuotationCreateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        quotation = services.submit_quotation(
            booking=booking,
            actor_user=request.user,
            **serializer.validated_data,
        )
        return success_response(
            data=QuotationSerializer(quotation, context={"request": request}).data,
            status_code=status.HTTP_201_CREATED,
        )


class BookingQuotationDetailView(APIView):
    """Retrieve a specific Price Estimate version for a booking."""

    permission_classes = [IsAuthenticated]

    @extend_schema(responses={200: QuotationSerializer}, tags=["Quotations"])
    def get(self, request, booking_id, pk):
        booking = get_object_or_404(Booking.objects.select_related("technician__user"), pk=booking_id)
        _require_participant(booking, request.user)
        services._sync_expired_pending_quotes(booking)
        quotation = get_object_or_404(
            Quotation.objects.select_related("technician__user", "booking"),
            pk=pk,
            booking=booking,
        )
        return success_response(data=QuotationSerializer(quotation, context={"request": request}).data)


class SupportSendEstimateView(APIView):
    """Support/Admin reviews a DRAFT Price Estimate and sends it to the Customer."""

    permission_classes = [IsSupportOrAdmin]

    @extend_schema(request=None, responses={200: QuotationSerializer}, tags=["Quotations"])
    def post(self, request, booking_id, pk):
        booking = get_object_or_404(Booking.objects.select_related("technician__user"), pk=booking_id)
        quotation = get_object_or_404(
            Quotation.objects.select_related("booking", "technician__user"),
            pk=pk,
            booking=booking,
        )
        sent = services.support_send_estimate_to_customer(quotation=quotation, support_user=request.user)
        return success_response(data=QuotationSerializer(sent, context={"request": request}).data)


class ApproveQuotationView(APIView):
    """Customer (or Support recording WhatsApp/Phone approval) approves a pending Price Estimate."""

    permission_classes = [IsCustomer | IsSupportOrAdmin]

    @extend_schema(request=QuotationApproveSerializer, responses={200: QuotationSerializer}, tags=["Quotations"])
    def post(self, request, booking_id, pk):
        booking = get_object_or_404(Booking, pk=booking_id)
        quotation = get_object_or_404(
            Quotation.objects.select_related("booking", "technician__user"),
            pk=pk,
            booking=booking,
        )
        serializer = QuotationApproveSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        approved = services.approve_quotation(
            quotation=quotation,
            actor_user=request.user,
            approval_channel=serializer.validated_data.get("approval_channel", "APP"),
            approval_note=serializer.validated_data.get("approval_note", ""),
        )
        return success_response(data=QuotationSerializer(approved, context={"request": request}).data)


class RejectQuotationView(APIView):
    """Customer (or Support recording offline rejection) declines a pending Price Estimate."""

    permission_classes = [IsCustomer | IsSupportOrAdmin]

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
            actor_user=request.user,
            reason=serializer.validated_data.get("reason", ""),
            approval_channel=serializer.validated_data.get("approval_channel", "APP"),
        )
        return success_response(data=QuotationSerializer(rejected, context={"request": request}).data)
