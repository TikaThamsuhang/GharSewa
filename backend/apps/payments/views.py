"""API views for viewing payment/earnings records and confirming cash payments."""
from django.shortcuts import get_object_or_404
from drf_spectacular.utils import extend_schema
from rest_framework import generics, status
from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView

from apps.accounts.models import UserRole
from apps.bookings.models import Booking
from apps.bookings.services import _require_participant
from common.exceptions import ServiceError
from common.permissions import IsAdminRole
from common.responses import success_response
from . import services
from .models import Payment
from .serializers import ConfirmCashPaymentSerializer, PaymentSerializer


@extend_schema(tags=["Payments"])
class PaymentListView(generics.ListAPIView):
    """List payment records (customer payments, technician earnings, or all for admin)."""

    permission_classes = [IsAuthenticated]
    serializer_class = PaymentSerializer

    def get_queryset(self):
        if getattr(self, "swagger_fake_view", False) or not self.request.user.is_authenticated:
            return Payment.objects.none()
        user = self.request.user
        base_qs = Payment.objects.select_related("booking__service", "booking__customer", "booking__technician__user")
        if user.is_staff or user.role == UserRole.ADMIN:
            return base_qs
        if user.role == UserRole.TECHNICIAN:
            return base_qs.filter(booking__technician__user=user)
        return base_qs.filter(booking__customer=user)


class BookingPaymentDetailView(APIView):
    """Retrieve payment status/record for a specific booking."""

    permission_classes = [IsAuthenticated]

    @extend_schema(responses={200: PaymentSerializer}, tags=["Payments"])
    def get(self, request, booking_id):
        booking = get_object_or_404(Booking.objects.select_related("technician__user"), pk=booking_id)
        _require_participant(booking, request.user)
        payment = Payment.objects.select_related("booking__service").filter(booking=booking).first()
        if not payment:
            raise ServiceError(
                code="PAYMENT_NOT_FOUND",
                message="No payment record exists for this booking yet.",
                status_code=status.HTTP_404_NOT_FOUND,
            )
        return success_response(data=PaymentSerializer(payment).data)


class ConfirmCashPaymentView(APIView):
    """Admin-only endpoint to confirm a cash payment for a booking (idempotent)."""

    permission_classes = [IsAdminRole]

    @extend_schema(request=ConfirmCashPaymentSerializer, responses={200: PaymentSerializer}, tags=["Payments Admin"])
    def post(self, request, booking_id):
        booking = get_object_or_404(Booking, pk=booking_id)
        serializer = ConfirmCashPaymentSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        payment, created = services.confirm_cash_payment(
            booking=booking,
            admin_user=request.user,
            **serializer.validated_data,
        )
        return success_response(
            data=PaymentSerializer(payment).data,
            status_code=status.HTTP_201_CREATED if created else status.HTTP_200_OK,
        )
