"""API views for GHARSEWA bookings, state transitions, direct agreements, disputes, and attachments."""
from django.shortcuts import get_object_or_404
from drf_spectacular.utils import extend_schema
from rest_framework import generics, status
from rest_framework.parsers import FormParser, MultiPartParser
from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView

from apps.accounts.models import UserRole
from common.permissions import IsAdminRole, IsCustomer, IsTechnician
from common.responses import success_response
from . import services
from .models import Booking
from .serializers import (
    BookingActivityLogSerializer,
    BookingAttachmentSerializer,
    BookingAttachmentUploadSerializer,
    BookingCreateSerializer,
    BookingSerializer,
    CompleteInspectionSerializer,
    DirectAgreementProposeSerializer,
    OptionalNoteSerializer,
    OptionalReasonSerializer,
    ReasonSerializer,
    ResolveDisputeSerializer,
    ScheduleInspectionSerializer,
)


def _get_booking_or_404(pk):
    return get_object_or_404(
        Booking.objects.select_related(
            "customer",
            "technician__user",
            "service__category",
            "address",
        ).prefetch_related("attachments__uploaded_by"),
        pk=pk,
    )


@extend_schema(tags=["Bookings"])
class BookingListCreateView(generics.ListAPIView):
    """List bookings belonging to the authenticated user or create a new booking (Customer)."""

    serializer_class = BookingSerializer

    def get_permissions(self):
        if self.request.method == "POST":
            return [IsCustomer()]
        return [IsAuthenticated()]

    def get_queryset(self):
        if getattr(self, "swagger_fake_view", False) or not self.request.user.is_authenticated:
            return Booking.objects.none()

        user = self.request.user
        base_qs = Booking.objects.select_related(
            "customer",
            "technician__user",
            "service__category",
            "address",
        ).prefetch_related("attachments__uploaded_by")

        if user.is_staff or user.role == UserRole.ADMIN:
            qs = base_qs
        elif user.role == UserRole.TECHNICIAN:
            qs = base_qs.filter(technician__user=user)
        else:
            qs = base_qs.filter(customer=user)

        if status_param := self.request.query_params.get("status"):
            qs = qs.filter(status=status_param)
        if booking_type := self.request.query_params.get("booking_type"):
            qs = qs.filter(booking_type=booking_type)
        return qs

    @extend_schema(request=BookingCreateSerializer, responses={201: BookingSerializer}, tags=["Bookings"])
    def post(self, request):
        serializer = BookingCreateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        booking = services.create_booking(
            customer=request.user,
            **serializer.validated_data,
        )
        return success_response(
            data=BookingSerializer(_get_booking_or_404(booking.pk), context={"request": request}).data,
            status_code=status.HTTP_201_CREATED,
        )


class BookingDetailView(APIView):
    """Retrieve a single booking (restricted to booking customer, assigned technician, or admin)."""

    permission_classes = [IsAuthenticated]

    @extend_schema(responses={200: BookingSerializer}, tags=["Bookings"])
    def get(self, request, pk):
        booking = _get_booking_or_404(pk)
        services._require_participant(booking, request.user)
        return success_response(data=BookingSerializer(booking, context={"request": request}).data)


class BookingHistoryView(APIView):
    """Retrieve full activity and status transition history for a booking."""

    permission_classes = [IsAuthenticated]

    @extend_schema(responses={200: BookingActivityLogSerializer(many=True)}, tags=["Bookings"])
    def get(self, request, pk):
        booking = _get_booking_or_404(pk)
        services._require_participant(booking, request.user)
        logs = booking.activity_logs.select_related("actor").all()
        return success_response(data=BookingActivityLogSerializer(logs, many=True).data)


class AcceptBookingView(APIView):
    permission_classes = [IsTechnician]

    @extend_schema(request=OptionalNoteSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = OptionalNoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.accept_booking(
            booking=booking,
            technician_user=request.user,
            note=serializer.validated_data.get("note", ""),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class RejectBookingView(APIView):
    permission_classes = [IsTechnician]

    @extend_schema(request=OptionalReasonSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = OptionalReasonSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.reject_booking(
            booking=booking,
            technician_user=request.user,
            reason=serializer.validated_data.get("reason", ""),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class ScheduleInspectionView(APIView):
    permission_classes = [IsTechnician]

    @extend_schema(request=ScheduleInspectionSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = ScheduleInspectionSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.schedule_inspection(
            booking=booking,
            technician_user=request.user,
            **serializer.validated_data,
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class CompleteInspectionView(APIView):
    permission_classes = [IsTechnician]

    @extend_schema(request=CompleteInspectionSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = CompleteInspectionSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.complete_inspection(
            booking=booking,
            technician_user=request.user,
            inspection_notes=serializer.validated_data.get("inspection_notes", ""),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class ProposeDirectAgreementView(APIView):
    permission_classes = [IsTechnician]

    @extend_schema(request=DirectAgreementProposeSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = DirectAgreementProposeSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.propose_direct_agreement(
            booking=booking,
            technician_user=request.user,
            **serializer.validated_data,
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class ApproveDirectAgreementView(APIView):
    permission_classes = [IsCustomer]

    @extend_schema(request=OptionalNoteSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = OptionalNoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.approve_direct_agreement(
            booking=booking,
            customer_user=request.user,
            note=serializer.validated_data.get("note", ""),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class StartWorkView(APIView):
    permission_classes = [IsTechnician]

    @extend_schema(request=OptionalNoteSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = OptionalNoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.start_work(
            booking=booking,
            technician_user=request.user,
            note=serializer.validated_data.get("note", ""),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class CompleteWorkView(APIView):
    permission_classes = [IsTechnician]

    @extend_schema(request=OptionalNoteSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = OptionalNoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.complete_work(
            booking=booking,
            technician_user=request.user,
            note=serializer.validated_data.get("note", ""),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class ConfirmCompletionView(APIView):
    permission_classes = [IsCustomer]

    @extend_schema(request=OptionalNoteSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = OptionalNoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.confirm_completion(
            booking=booking,
            customer_user=request.user,
            note=serializer.validated_data.get("note", ""),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class CancelBookingView(APIView):
    permission_classes = [IsAuthenticated]

    @extend_schema(request=ReasonSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = ReasonSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.cancel_booking(
            booking=booking,
            user=request.user,
            reason=serializer.validated_data["reason"],
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class DisputeBookingView(APIView):
    permission_classes = [IsAuthenticated]

    @extend_schema(request=ReasonSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = ReasonSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.dispute_booking(
            booking=booking,
            user=request.user,
            reason=serializer.validated_data["reason"],
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class ResolveDisputeView(APIView):
    permission_classes = [IsAdminRole]

    @extend_schema(request=ResolveDisputeSerializer, responses={200: BookingSerializer}, tags=["Bookings Admin"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = ResolveDisputeSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.resolve_dispute(
            booking=booking,
            admin_user=request.user,
            resolution_status=serializer.validated_data["status"],
            reason=serializer.validated_data["reason"],
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class BookingAttachmentUploadView(APIView):
    permission_classes = [IsAuthenticated]
    parser_classes = [MultiPartParser, FormParser]

    @extend_schema(request=BookingAttachmentUploadSerializer, responses={201: BookingAttachmentSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = BookingAttachmentUploadSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        attachment = services.add_booking_attachment(
            booking=booking,
            user=request.user,
            **serializer.validated_data,
        )
        return success_response(
            data=BookingAttachmentSerializer(attachment, context={"request": request}).data,
            status_code=status.HTTP_201_CREATED,
        )
