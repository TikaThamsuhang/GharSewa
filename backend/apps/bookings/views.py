"""API views for GHARSEWA bookings, state transitions, direct agreements, disputes, and attachments."""
from django.shortcuts import get_object_or_404
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import generics, status
from rest_framework.parsers import FormParser, MultiPartParser
from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView

from apps.accounts.models import UserRole
from apps.technicians.services import find_eligible_technicians_for_service
from common.permissions import IsAdminRole, IsCustomer, IsSupportOrAdmin, IsTechnician
from common.responses import success_response
from . import services
from .models import (
    Booking,
    BookingStatus,
    BookingTechnicianAssignment,
)
from .serializers import (
    BookingActivityLogSerializer,
    BookingAttachmentSerializer,
    BookingAttachmentUploadSerializer,
    BookingCreateSerializer,
    BookingHoldSerializer,
    BookingSerializer,
    BookingTechnicianAssignmentSerializer,
    CompleteInspectionSerializer,
    DirectAgreementProposeSerializer,
    OptionalNoteSerializer,
    OptionalReasonSerializer,
    ReasonSerializer,
    ResolveDisputeSerializer,
    ScheduleInspectionSerializer,
    SupportAssignTechnicianSerializer,
    SupportClaimBookingSerializer,
    SupportCommunicationNoteSerializer,
    SupportConfirmAppointmentSerializer,
    SupportCreateBookingSerializer,
    SupportUpdateBookingSerializer,
)


def _get_booking_or_404(pk):
    return get_object_or_404(
        Booking.objects.select_related(
            "customer",
            "technician__user",
            "service__category",
            "address",
            "payment",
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
            "payment",
        ).prefetch_related("attachments__uploaded_by")

        if user.is_staff or user.role in {UserRole.ADMIN, UserRole.CUSTOMER_SUPPORT}:
            qs = base_qs
        elif user.role == UserRole.TECHNICIAN:
            qs = base_qs.filter(technician__user=user)
        else:
            qs = base_qs.filter(customer=user)

        if status_param := self.request.query_params.get("status"):
            qs = qs.filter(status=status_param)
        if booking_type := self.request.query_params.get("booking_type"):
            qs = qs.filter(booking_type=booking_type)
        if business_model := self.request.query_params.get("business_model"):
            qs = qs.filter(business_model=business_model)
        if source_channel := self.request.query_params.get("source_channel"):
            qs = qs.filter(source_channel=source_channel)
        if mine := self.request.query_params.get("assigned_to_me"):
            if mine.lower() in {"true", "1"}:
                qs = qs.filter(assigned_support=user)
        if unassigned := self.request.query_params.get("unassigned_support"):
            if unassigned.lower() in {"true", "1"}:
                qs = qs.filter(assigned_support__isnull=True)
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
        logs = booking.activity_logs.select_related("actor", "decision_maker", "recorded_by").all()
        return success_response(data=BookingActivityLogSerializer(logs, many=True).data)


class AcceptBookingView(APIView):
    permission_classes = [IsTechnician | IsSupportOrAdmin]

    @extend_schema(request=OptionalNoteSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = OptionalNoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.accept_booking(
            booking=booking,
            actor_user=request.user,
            note=serializer.validated_data.get("note", ""),
            channel=serializer.validated_data.get("channel", ""),
            decision_timestamp=serializer.validated_data.get("decision_timestamp"),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class RejectBookingView(APIView):
    permission_classes = [IsTechnician | IsSupportOrAdmin]

    @extend_schema(request=OptionalReasonSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = OptionalReasonSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.reject_booking(
            booking=booking,
            actor_user=request.user,
            reason=serializer.validated_data.get("reason", ""),
            channel=serializer.validated_data.get("channel", ""),
            decision_timestamp=serializer.validated_data.get("decision_timestamp"),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class ScheduleInspectionView(APIView):
    permission_classes = [IsTechnician | IsSupportOrAdmin]

    @extend_schema(request=ScheduleInspectionSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = ScheduleInspectionSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.schedule_inspection(
            booking=booking,
            actor_user=request.user,
            **serializer.validated_data,
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class CompleteInspectionView(APIView):
    permission_classes = [IsTechnician | IsSupportOrAdmin]

    @extend_schema(request=CompleteInspectionSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = CompleteInspectionSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.complete_inspection(
            booking=booking,
            actor_user=request.user,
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
    permission_classes = [IsTechnician | IsSupportOrAdmin]

    @extend_schema(request=OptionalNoteSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = OptionalNoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.start_work(
            booking=booking,
            technician_user=request.user,
            note=serializer.validated_data.get("note", ""),
            channel=serializer.validated_data.get("channel", ""),
            decision_timestamp=serializer.validated_data.get("decision_timestamp"),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class CompleteWorkView(APIView):
    permission_classes = [IsTechnician | IsSupportOrAdmin]

    @extend_schema(request=OptionalNoteSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = OptionalNoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.complete_work(
            booking=booking,
            technician_user=request.user,
            note=serializer.validated_data.get("note", ""),
            channel=serializer.validated_data.get("channel", ""),
            decision_timestamp=serializer.validated_data.get("decision_timestamp"),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class ConfirmCompletionView(APIView):
    permission_classes = [IsCustomer | IsSupportOrAdmin]

    @extend_schema(request=OptionalNoteSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = OptionalNoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.confirm_completion(
            booking=booking,
            customer_user=request.user,
            note=serializer.validated_data.get("note", ""),
            channel=serializer.validated_data.get("channel", ""),
            decision_timestamp=serializer.validated_data.get("decision_timestamp"),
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


class SupportBookingCreateView(APIView):
    """Support/Admin manual booking creation for Phone or WhatsApp customers."""

    permission_classes = [IsSupportOrAdmin]

    @extend_schema(request=SupportCreateBookingSerializer, responses={201: BookingSerializer}, tags=["Support Bookings"])
    def post(self, request):
        serializer = SupportCreateBookingSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        booking = services.support_create_booking(
            support_user=request.user,
            data=serializer.validated_data,
        )
        return success_response(
            data=BookingSerializer(_get_booking_or_404(booking.pk), context={"request": request}).data,
            status_code=status.HTTP_201_CREATED,
        )


class SupportBookingUpdateView(APIView):
    """Support/Admin edits missing details on a booking request."""

    permission_classes = [IsSupportOrAdmin]

    @extend_schema(request=SupportUpdateBookingSerializer, responses={200: BookingSerializer}, tags=["Support Bookings"])
    def patch(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = SupportUpdateBookingSerializer(data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        services.support_update_booking(
            booking=booking,
            support_user=request.user,
            **serializer.validated_data,
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class SupportEligibleTechniciansView(APIView):
    """Return verified, eligible technicians + schedules + workload for Support coordination."""

    permission_classes = [IsSupportOrAdmin]

    @extend_schema(responses={200: OpenApiTypes.OBJECT}, tags=["Support Bookings"])
    def get(self, request, pk):
        booking = _get_booking_or_404(pk)
        results = find_eligible_technicians_for_service(
            service=booking.service,
            city=booking.address.city,
            district=booking.address.district,
            ward_number=booking.address.ward_number,
            target_dt=booking.preferred_datetime,
            include_unmatched=True,
        )
        payload = [
            {
                "id": str(item["technician"].id),
                "full_name": item["technician"].user.full_name,
                "phone_number": item["technician"].user.phone_number,
                "average_rating": str(item["technician"].average_rating),
                "total_reviews": item["technician"].total_reviews,
                "years_experience": item["technician"].years_experience,
                "eligible": item["eligible"],
                "reasons": item["reasons"],
                "active_job_count": item["active_job_count"],
                "service_areas": [str(a) for a in item["technician"].service_areas.filter(is_active=True)],
                "services": item["services"],
                "is_available": item["is_available"],
                "matches_service": item["matches_service"],
            }
            for item in results
        ]
        return success_response(data=payload)


class SupportAssignTechnicianView(APIView):
    """Support/Admin assigns or replaces a verified technician on a Managed booking."""

    permission_classes = [IsSupportOrAdmin]

    @extend_schema(request=SupportAssignTechnicianSerializer, responses={200: BookingSerializer}, tags=["Support Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = SupportAssignTechnicianSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.support_assign_technician(
            booking=booking,
            technician=serializer.validated_data["technician"],
            support_user=request.user,
            note=serializer.validated_data.get("note", ""),
            replacement_reason=serializer.validated_data.get("replacement_reason", ""),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class SupportConfirmAppointmentView(APIView):
    """Support/Admin confirms the coordinated service appointment timestamp."""

    permission_classes = [IsSupportOrAdmin]

    @extend_schema(request=SupportConfirmAppointmentSerializer, responses={200: BookingSerializer}, tags=["Support Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = SupportConfirmAppointmentSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.support_confirm_appointment(
            booking=booking,
            support_user=request.user,
            scheduled_appointment_at=serializer.validated_data["scheduled_appointment_at"],
            note=serializer.validated_data.get("note", ""),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class ApproveInspectionFeeView(APIView):
    """Customer or Support records approval of a disclosed inspection fee."""

    permission_classes = [IsCustomer | IsSupportOrAdmin]

    @extend_schema(request=OptionalNoteSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = OptionalNoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.approve_inspection_fee(
            booking=booking,
            actor_user=request.user,
            note=serializer.validated_data.get("note", ""),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class RejectWorkView(APIView):
    """Customer or Support rejects submitted work so technician can rework or dispute."""

    permission_classes = [IsCustomer | IsSupportOrAdmin]

    @extend_schema(request=ReasonSerializer, responses={200: BookingSerializer}, tags=["Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = ReasonSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.reject_work(
            booking=booking,
            actor_user=request.user,
            reason=serializer.validated_data["reason"],
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class PlaceOnHoldView(APIView):
    permission_classes = [IsSupportOrAdmin]

    @extend_schema(request=BookingHoldSerializer, responses={200: BookingSerializer}, tags=["Support Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = BookingHoldSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.place_booking_on_hold(
            booking=booking,
            support_user=request.user,
            reason=serializer.validated_data["reason"],
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class ResumeFromHoldView(APIView):
    permission_classes = [IsSupportOrAdmin]

    @extend_schema(request=OptionalNoteSerializer, responses={200: BookingSerializer}, tags=["Support Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = OptionalNoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.resume_booking_from_hold(
            booking=booking,
            support_user=request.user,
            note=serializer.validated_data.get("note", ""),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class SupportDashboardSummaryView(APIView):
    """Operational counts and queue summary for Customer Support staff."""

    permission_classes = [IsSupportOrAdmin]

    @extend_schema(responses={200: OpenApiTypes.OBJECT}, tags=["Support Bookings"])
    def get(self, request):
        from apps.complaints.models import Complaint, ComplaintStatus

        return success_response(
            data={
                "requested": Booking.objects.filter(status=BookingStatus.REQUESTED).count(),
                "technician_assigned": Booking.objects.filter(status=BookingStatus.TECHNICIAN_ASSIGNED).count(),
                "technician_declined": Booking.objects.filter(status=BookingStatus.TECHNICIAN_DECLINED).count(),
                "estimate_received": Booking.objects.filter(status=BookingStatus.ESTIMATE_RECEIVED).count(),
                "awaiting_customer_approval": Booking.objects.filter(
                    status__in={BookingStatus.AWAITING_CUSTOMER_APPROVAL, BookingStatus.QUOTATION_SENT}
                ).count(),
                "in_progress": Booking.objects.filter(status=BookingStatus.IN_PROGRESS).count(),
                "work_submitted": Booking.objects.filter(status=BookingStatus.WORK_SUBMITTED).count(),
                "awaiting_payment": Booking.objects.filter(status=BookingStatus.AWAITING_PAYMENT).count(),
                "on_hold": Booking.objects.filter(status=BookingStatus.ON_HOLD).count(),
                "disputed": Booking.objects.filter(status=BookingStatus.DISPUTED).count(),
                "completed": Booking.objects.filter(status=BookingStatus.COMPLETED).count(),
                "my_assigned": Booking.objects.filter(assigned_support=request.user).exclude(
                    status__in={BookingStatus.COMPLETED, BookingStatus.CANCELLED}
                ).count(),
                "unassigned_support": Booking.objects.filter(assigned_support__isnull=True).exclude(
                    status__in={BookingStatus.COMPLETED, BookingStatus.CANCELLED}
                ).count(),
                "open_complaints": Complaint.objects.filter(
                    status__in={ComplaintStatus.OPEN, ComplaintStatus.IN_REVIEW}
                ).count(),
            }
        )


class SupportClaimBookingView(APIView):
    """Claim, take over, or release Customer Support ownership of a Managed booking."""

    permission_classes = [IsSupportOrAdmin]

    @extend_schema(request=SupportClaimBookingSerializer, responses={200: BookingSerializer}, tags=["Support Bookings"])
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = SupportClaimBookingSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        services.support_claim_booking(
            booking=booking,
            support_user=request.user,
            release=serializer.validated_data.get("release", False),
            takeover=serializer.validated_data.get("takeover", False),
            note=serializer.validated_data.get("note", ""),
        )
        return success_response(data=BookingSerializer(_get_booking_or_404(pk), context={"request": request}).data)


class SupportCommunicationNoteView(APIView):
    """Record an official WhatsApp / Phone / Internal coordination outcome in booking activity logs."""

    permission_classes = [IsSupportOrAdmin]

    @extend_schema(
        request=SupportCommunicationNoteSerializer,
        responses={201: BookingActivityLogSerializer},
        tags=["Support Bookings"],
    )
    def post(self, request, pk):
        booking = _get_booking_or_404(pk)
        serializer = SupportCommunicationNoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        entry = services.record_support_communication(
            booking=booking,
            support_user=request.user,
            **serializer.validated_data,
        )
        return success_response(
            data=BookingActivityLogSerializer(entry).data,
            status_code=status.HTTP_201_CREATED,
        )


class BookingAssignmentsHistoryView(APIView):
    """Support/Admin-only technician assignment & replacement history."""

    permission_classes = [IsSupportOrAdmin]

    @extend_schema(responses={200: BookingTechnicianAssignmentSerializer(many=True)}, tags=["Support Bookings"])
    def get(self, request, pk):
        booking = _get_booking_or_404(pk)
        qs = booking.technician_assignments.select_related("technician__user", "assigned_by").all()
        return success_response(data=BookingTechnicianAssignmentSerializer(qs, many=True).data)
