"""API views for viewing payment records, online demo checkout verification, and cash confirmation."""
from django.shortcuts import get_object_or_404
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import generics, status
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView

from apps.accounts.models import UserRole
from apps.bookings.models import Booking
from apps.bookings.serializers import BookingSerializer
from apps.bookings.services import _require_participant
from apps.bookings.views import _get_booking_or_404
from apps.technicians.services import get_or_create_technician_profile
from common.exceptions import ServiceError
from common.permissions import IsAdminRole, IsCustomer, IsSupportOrAdmin, IsTechnician
from common.responses import success_response
from . import services
from .models import Payment, TechnicianEarning, TechnicianPayout, TechnicianPayoutMethod
from .serializers import (
    ConfirmCashPaymentSerializer,
    ConfirmManualPaymentSerializer,
    GenerateWeeklyPayoutSerializer,
    InitiateOnlinePaymentSerializer,
    MarkPayoutFailedSerializer,
    MarkPayoutPaidSerializer,
    PaymentRefundSerializer,
    PaymentSerializer,
    RefundPaymentSerializer,
    TechnicianEarningSerializer,
    TechnicianPayoutMethodSerializer,
    TechnicianPayoutSerializer,
    VerifyOnlinePaymentSerializer,
)


class PaymentConfigView(APIView):
    """Return active online payment configuration (including whether Demo Mode is enabled)."""

    permission_classes = [IsAuthenticated]

    @extend_schema(responses={200: OpenApiTypes.OBJECT}, tags=["Payments"])
    def get(self, request):
        return success_response(data=services.get_payment_config())


@extend_schema(tags=["Payments"])
class PaymentListView(generics.ListAPIView):
    """List payment records (customer payments, technician earnings, or all for admin)."""

    permission_classes = [IsAuthenticated]
    serializer_class = PaymentSerializer

    def get_queryset(self):
        if getattr(self, "swagger_fake_view", False) or not self.request.user.is_authenticated:
            return Payment.objects.none()
        user = self.request.user
        base_qs = Payment.objects.select_related(
            "booking__service", "booking__customer", "booking__technician__user"
        ).prefetch_related("attempts")
        if user.is_staff or user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}:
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
        payment = (
            Payment.objects.select_related("booking__service")
            .prefetch_related("attempts")
            .filter(booking=booking)
            .first()
        )
        if not payment:
            raise ServiceError(
                code="PAYMENT_NOT_FOUND",
                message="No payment record exists for this booking yet.",
                status_code=status.HTTP_404_NOT_FOUND,
            )
        return success_response(data=PaymentSerializer(payment, context={"request": request}).data)


class InitiateOnlinePaymentView(APIView):
    """Customer endpoint to initiate an online (or Demo Mode) payment attempt."""

    permission_classes = [IsCustomer]

    @extend_schema(request=InitiateOnlinePaymentSerializer, responses={200: PaymentSerializer}, tags=["Payments"])
    def post(self, request, booking_id):
        booking = get_object_or_404(Booking, pk=booking_id)
        serializer = InitiateOnlinePaymentSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        payment = services.initiate_online_payment(
            booking=booking,
            customer_user=request.user,
            **serializer.validated_data,
        )
        return success_response(data=PaymentSerializer(payment, context={"request": request}).data)


class VerifyOnlinePaymentView(APIView):
    """Customer/callback endpoint to verify payment server-side and complete the booking."""

    permission_classes = [IsCustomer]

    @extend_schema(request=VerifyOnlinePaymentSerializer, responses={200: OpenApiTypes.OBJECT}, tags=["Payments"])
    def post(self, request, booking_id):
        booking = get_object_or_404(Booking, pk=booking_id)
        serializer = VerifyOnlinePaymentSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        payment, updated_booking, newly_verified = services.verify_online_payment(
            booking=booking,
            customer_user=request.user,
            **serializer.validated_data,
        )
        booking_data = BookingSerializer(
            _get_booking_or_404(updated_booking.pk),
            context={"request": request},
        ).data
        return success_response(
            data={
                "payment": PaymentSerializer(payment, context={"request": request}).data,
                "booking": booking_data,
                "newly_verified": newly_verified,
            },
        )


class SupportRecordDemoPaymentView(APIView):
    """Support/Admin dev-only endpoint to record a simulated Demo payment on behalf of a customer."""

    permission_classes = [IsSupportOrAdmin]

    @extend_schema(request=InitiateOnlinePaymentSerializer, responses={200: OpenApiTypes.OBJECT}, tags=["Payments"])
    def post(self, request, booking_id):
        booking = get_object_or_404(Booking, pk=booking_id)
        serializer = InitiateOnlinePaymentSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        payment, updated_booking = services.support_record_demo_payment(
            booking=booking,
            support_user=request.user,
            payment_method=serializer.validated_data.get("payment_method", "DEMO"),
            channel=str(request.data.get("channel", "WHATSAPP")).upper(),
            notes=str(request.data.get("notes", "")),
        )
        booking_data = BookingSerializer(
            _get_booking_or_404(updated_booking.pk),
            context={"request": request},
        ).data
        return success_response(
            data={
                "payment": PaymentSerializer(payment, context={"request": request}).data,
                "booking": booking_data,
            },
        )


class SupportConfirmManualPaymentView(APIView):
    """Support/Admin endpoint to confirm a real offline/WhatsApp QR payment with optional receipt screenshot."""

    permission_classes = [IsSupportOrAdmin]
    parser_classes = [MultiPartParser, FormParser, JSONParser]

    @extend_schema(request=ConfirmManualPaymentSerializer, responses={200: OpenApiTypes.OBJECT}, tags=["Payments"])
    def post(self, request, booking_id):
        booking = get_object_or_404(Booking, pk=booking_id)
        serializer = ConfirmManualPaymentSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        payment, updated_booking = services.confirm_manual_payment(
            booking=booking,
            support_user=request.user,
            payment_method=serializer.validated_data["payment_method"],
            channel=serializer.validated_data["channel"],
            transaction_reference=serializer.validated_data.get("transaction_reference", ""),
            notes=serializer.validated_data.get("notes", ""),
            receipt_image=serializer.validated_data.get("receipt_image"),
            idempotency_key=serializer.validated_data.get("idempotency_key"),
        )
        booking_data = BookingSerializer(
            _get_booking_or_404(updated_booking.pk),
            context={"request": request},
        ).data
        return success_response(
            data={
                "payment": PaymentSerializer(payment, context={"request": request}).data,
                "booking": booking_data,
            },
        )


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
            data=PaymentSerializer(payment, context={"request": request}).data,
            status_code=status.HTTP_201_CREATED if created else status.HTTP_200_OK,
        )


class RefundPaymentView(APIView):
    """Admin-only endpoint to record a customer payment refund & reverse unpaid earnings."""

    permission_classes = [IsAdminRole]

    @extend_schema(request=RefundPaymentSerializer, responses={200: PaymentRefundSerializer}, tags=["Payments Admin"])
    def post(self, request, booking_id):
        booking = get_object_or_404(Booking, pk=booking_id)
        serializer = RefundPaymentSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        refund = services.refund_payment(
            booking=booking,
            admin_user=request.user,
            **serializer.validated_data,
        )
        return success_response(data=PaymentRefundSerializer(refund).data)


class TechnicianPayoutMethodListCreateView(APIView):
    """Technician manages preferred Bank Transfer or eSewa/Khalti payout methods."""

    permission_classes = [IsTechnician]

    @extend_schema(responses={200: TechnicianPayoutMethodSerializer(many=True)}, tags=["Technician Earnings"])
    def get(self, request):
        profile = get_or_create_technician_profile(request.user)
        qs = TechnicianPayoutMethod.objects.filter(technician=profile, is_active=True)
        return success_response(data=TechnicianPayoutMethodSerializer(qs, many=True).data)

    @extend_schema(request=TechnicianPayoutMethodSerializer, responses={201: TechnicianPayoutMethodSerializer}, tags=["Technician Earnings"])
    def post(self, request):
        profile = get_or_create_technician_profile(request.user)
        serializer = TechnicianPayoutMethodSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        method = services.upsert_payout_method(
            technician_profile=profile,
            data=serializer.validated_data,
        )
        return success_response(
            data=TechnicianPayoutMethodSerializer(method).data,
            status_code=status.HTTP_201_CREATED,
        )


class TechnicianOwnEarningsView(APIView):
    """Technician views gross/commission/net earnings breakdown and balances."""

    permission_classes = [IsTechnician]

    @extend_schema(responses={200: OpenApiTypes.OBJECT}, tags=["Technician Earnings"])
    def get(self, request):
        profile = get_or_create_technician_profile(request.user)
        earnings = TechnicianEarning.objects.select_related("booking__service", "technician__user").filter(
            technician=profile
        )
        summary = services.get_technician_earnings_summary(profile)
        return success_response(
            data={
                "summary": summary,
                "earnings": TechnicianEarningSerializer(earnings, many=True).data,
            }
        )


class TechnicianOwnPayoutListView(APIView):
    """Technician views weekly payout batch history and statuses."""

    permission_classes = [IsTechnician]

    @extend_schema(responses={200: TechnicianPayoutSerializer(many=True)}, tags=["Technician Earnings"])
    def get(self, request):
        profile = get_or_create_technician_profile(request.user)
        payouts = TechnicianPayout.objects.prefetch_related("items__earning__booking__service").filter(
            technician=profile
        )
        return success_response(data=TechnicianPayoutSerializer(payouts, many=True).data)


class AdminFinancialSummaryView(APIView):
    """Admin-only financial dashboard summary."""

    permission_classes = [IsAdminRole]

    @extend_schema(responses={200: OpenApiTypes.OBJECT}, tags=["Payments Admin"])
    def get(self, request):
        return success_response(data=services.get_admin_financial_summary())


class AdminPayoutListGenerateView(APIView):
    """Admin lists weekly payout batches or generates Monday payout batches for closed Mon–Sun earnings."""

    permission_classes = [IsAdminRole]

    @extend_schema(responses={200: TechnicianPayoutSerializer(many=True)}, tags=["Payments Admin"])
    def get(self, request):
        qs = TechnicianPayout.objects.select_related("technician__user", "processed_by").prefetch_related(
            "items__earning__booking__service"
        )
        if status_param := request.query_params.get("status"):
            qs = qs.filter(status=status_param)
        return success_response(data=TechnicianPayoutSerializer(qs, many=True).data)

    @extend_schema(request=GenerateWeeklyPayoutSerializer, responses={201: TechnicianPayoutSerializer(many=True)}, tags=["Payments Admin"])
    def post(self, request):
        serializer = GenerateWeeklyPayoutSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        payouts = services.generate_weekly_payouts(
            admin_user=request.user,
            **serializer.validated_data,
        )
        return success_response(
            data=TechnicianPayoutSerializer(payouts, many=True).data,
            status_code=status.HTTP_201_CREATED,
        )


class AdminPayoutProcessView(APIView):
    """Admin moves a PENDING or FAILED payout batch into PROCESSING."""

    permission_classes = [IsAdminRole]

    @extend_schema(request=None, responses={200: TechnicianPayoutSerializer}, tags=["Payments Admin"])
    def post(self, request, pk):
        payout = get_object_or_404(TechnicianPayout, pk=pk)
        updated = services.mark_payout_processing(
            payout=payout,
            admin_user=request.user,
            notes=str(request.data.get("notes", "")),
        )
        return success_response(data=TechnicianPayoutSerializer(updated).data)


class AdminPayoutMarkPaidView(APIView):
    """Admin authorizes and confirms a completed payout transfer with transaction reference."""

    permission_classes = [IsAdminRole]

    @extend_schema(request=MarkPayoutPaidSerializer, responses={200: TechnicianPayoutSerializer}, tags=["Payments Admin"])
    def post(self, request, pk):
        payout = get_object_or_404(TechnicianPayout, pk=pk)
        serializer = MarkPayoutPaidSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        updated = services.authorize_mark_payout_paid(
            payout=payout,
            admin_user=request.user,
            **serializer.validated_data,
        )
        return success_response(data=TechnicianPayoutSerializer(updated).data)


class AdminPayoutMarkFailedView(APIView):
    """Admin marks a payout transfer FAILED so payable balance remains available for retry."""

    permission_classes = [IsAdminRole]

    @extend_schema(request=MarkPayoutFailedSerializer, responses={200: TechnicianPayoutSerializer}, tags=["Payments Admin"])
    def post(self, request, pk):
        payout = get_object_or_404(TechnicianPayout, pk=pk)
        serializer = MarkPayoutFailedSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        updated = services.mark_payout_failed(
            payout=payout,
            admin_user=request.user,
            **serializer.validated_data,
        )
        return success_response(data=TechnicianPayoutSerializer(updated).data)
