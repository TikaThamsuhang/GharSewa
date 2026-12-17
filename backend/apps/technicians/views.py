"""API views for technician profile, verification, offerings, public discovery, and admin ID review."""
import mimetypes
from django.http import FileResponse
from django.shortcuts import get_object_or_404
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import generics, status
from rest_framework.parsers import FormParser, MultiPartParser
from rest_framework.permissions import AllowAny
from rest_framework.views import APIView

from common.exceptions import ServiceError
from common.permissions import IsAdminRole, IsDirectMarketplaceActive, IsTechnician
from common.responses import success_response
from . import services
from .models import (
    TechnicianProfile,
    TechnicianService,
    TechnicianServiceArea,
    TechnicianUnavailablePeriod,
)
from .serializers import (
    AdminVerificationDecisionSerializer,
    PublicTechnicianSerializer,
    TechnicianOwnProfileSerializer,
    TechnicianServiceAreaSerializer,
    TechnicianServiceSerializer,
    TechnicianServiceUpdateSerializer,
    TechnicianUnavailablePeriodSerializer,
    TechnicianVerificationLogSerializer,
    TechnicianVerificationUploadSerializer,
    TechnicianWorkingScheduleSerializer,
)


class TechnicianOwnProfileView(APIView):
    """Retrieve or update the authenticated technician's profile and availability."""

    permission_classes = [IsTechnician]

    @extend_schema(responses={200: TechnicianOwnProfileSerializer}, tags=["Technicians"])
    def get(self, request):
        profile = services.get_or_create_technician_profile(request.user)
        return success_response(
            data=TechnicianOwnProfileSerializer(profile, context={"request": request}).data
        )

    @extend_schema(request=TechnicianOwnProfileSerializer, responses={200: TechnicianOwnProfileSerializer}, tags=["Technicians"])
    def patch(self, request):
        profile = services.get_or_create_technician_profile(request.user)
        serializer = TechnicianOwnProfileSerializer(profile, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return success_response(
            data=TechnicianOwnProfileSerializer(profile, context={"request": request}).data
        )


class TechnicianVerificationSubmitView(APIView):
    """Submit or resubmit citizenship/NID verification document."""

    permission_classes = [IsTechnician]
    parser_classes = [MultiPartParser, FormParser]

    @extend_schema(request=TechnicianVerificationUploadSerializer, responses={200: TechnicianOwnProfileSerializer}, tags=["Technicians"])
    def post(self, request):
        profile = services.get_or_create_technician_profile(request.user)
        serializer = TechnicianVerificationUploadSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        updated = services.submit_verification_document(
            profile=profile,
            actor=request.user,
            **serializer.validated_data,
        )
        return success_response(
            data=TechnicianOwnProfileSerializer(updated, context={"request": request}).data
        )


class TechnicianVerificationLogsView(APIView):
    """View own verification submission and review history."""

    permission_classes = [IsTechnician]

    @extend_schema(responses={200: TechnicianVerificationLogSerializer(many=True)}, tags=["Technicians"])
    def get(self, request):
        profile = services.get_or_create_technician_profile(request.user)
        logs = profile.verification_logs.select_related("actor").all()
        return success_response(data=TechnicianVerificationLogSerializer(logs, many=True).data)


class TechnicianServiceListCreateView(APIView):
    """List or add service offerings for the authenticated technician."""

    permission_classes = [IsTechnician]

    @extend_schema(responses={200: TechnicianServiceSerializer(many=True)}, tags=["Technicians"])
    def get(self, request):
        profile = services.get_or_create_technician_profile(request.user)
        offerings = profile.services.select_related("service__category").all()
        return success_response(data=TechnicianServiceSerializer(offerings, many=True).data)

    @extend_schema(request=TechnicianServiceSerializer, responses={201: TechnicianServiceSerializer}, tags=["Technicians"])
    def post(self, request):
        profile = services.get_or_create_technician_profile(request.user)
        serializer = TechnicianServiceSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        offering = services.add_technician_service(
            profile=profile,
            **serializer.validated_data,
        )
        return success_response(
            data=TechnicianServiceSerializer(offering).data,
            status_code=status.HTTP_201_CREATED,
        )


class TechnicianServiceDetailView(APIView):
    """Update or remove one of the authenticated technician's service offerings."""

    permission_classes = [IsTechnician]

    def _get_offering(self, request, pk):
        profile = services.get_or_create_technician_profile(request.user)
        return get_object_or_404(TechnicianService, pk=pk, technician=profile)

    @extend_schema(request=TechnicianServiceUpdateSerializer, responses={200: TechnicianServiceSerializer}, tags=["Technicians"])
    def patch(self, request, pk):
        offering = self._get_offering(request, pk)
        serializer = TechnicianServiceUpdateSerializer(offering, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return success_response(data=TechnicianServiceSerializer(offering).data)

    @extend_schema(responses={200: OpenApiTypes.OBJECT}, tags=["Technicians"])
    def delete(self, request, pk):
        offering = self._get_offering(request, pk)
        offering.delete()
        return success_response(data={"message": "Service offering removed."})


class TechnicianAreaListCreateView(APIView):
    """List or add service areas for the authenticated technician."""

    permission_classes = [IsTechnician]

    @extend_schema(responses={200: TechnicianServiceAreaSerializer(many=True)}, tags=["Technicians"])
    def get(self, request):
        profile = services.get_or_create_technician_profile(request.user)
        return success_response(
            data=TechnicianServiceAreaSerializer(profile.service_areas.all(), many=True).data
        )

    @extend_schema(request=TechnicianServiceAreaSerializer, responses={201: TechnicianServiceAreaSerializer}, tags=["Technicians"])
    def post(self, request):
        profile = services.get_or_create_technician_profile(request.user)
        serializer = TechnicianServiceAreaSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        area = services.add_technician_area(
            profile=profile,
            city=serializer.validated_data["city"],
            district=serializer.validated_data["district"],
            ward_number=serializer.validated_data.get("ward_number"),
        )
        return success_response(
            data=TechnicianServiceAreaSerializer(area).data,
            status_code=status.HTTP_201_CREATED,
        )


class TechnicianAreaDetailView(APIView):
    """Delete one of the authenticated technician's service areas."""

    permission_classes = [IsTechnician]

    @extend_schema(responses={200: OpenApiTypes.OBJECT}, tags=["Technicians"])
    def delete(self, request, pk):
        profile = services.get_or_create_technician_profile(request.user)
        area = get_object_or_404(TechnicianServiceArea, pk=pk, technician=profile)
        area.delete()
        return success_response(data={"message": "Service area removed."})


class TechnicianWorkingScheduleListUpsertView(APIView):
    """List or configure weekly working schedules for the authenticated technician."""

    permission_classes = [IsTechnician]

    @extend_schema(responses={200: TechnicianWorkingScheduleSerializer(many=True)}, tags=["Technicians"])
    def get(self, request):
        profile = services.get_or_create_technician_profile(request.user)
        return success_response(
            data=TechnicianWorkingScheduleSerializer(profile.working_schedules.all(), many=True).data
        )

    @extend_schema(request=TechnicianWorkingScheduleSerializer, responses={200: TechnicianWorkingScheduleSerializer}, tags=["Technicians"])
    def post(self, request):
        profile = services.get_or_create_technician_profile(request.user)
        serializer = TechnicianWorkingScheduleSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        sched = services.upsert_working_schedule(
            profile=profile,
            day_of_week=serializer.validated_data["day_of_week"],
            is_working=serializer.validated_data.get("is_working", True),
            start_time=serializer.validated_data["start_time"],
            end_time=serializer.validated_data["end_time"],
        )
        return success_response(data=TechnicianWorkingScheduleSerializer(sched).data)


class TechnicianUnavailablePeriodListCreateView(APIView):
    """List or add unavailable/leave blocks for the authenticated technician."""

    permission_classes = [IsTechnician]

    @extend_schema(responses={200: TechnicianUnavailablePeriodSerializer(many=True)}, tags=["Technicians"])
    def get(self, request):
        profile = services.get_or_create_technician_profile(request.user)
        return success_response(
            data=TechnicianUnavailablePeriodSerializer(profile.unavailable_periods.all(), many=True).data
        )

    @extend_schema(request=TechnicianUnavailablePeriodSerializer, responses={201: TechnicianUnavailablePeriodSerializer}, tags=["Technicians"])
    def post(self, request):
        profile = services.get_or_create_technician_profile(request.user)
        serializer = TechnicianUnavailablePeriodSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        block = TechnicianUnavailablePeriod.objects.create(
            technician=profile,
            **serializer.validated_data,
        )
        return success_response(
            data=TechnicianUnavailablePeriodSerializer(block).data,
            status_code=status.HTTP_201_CREATED,
        )


class TechnicianUnavailablePeriodDetailView(APIView):
    """Delete an unavailable period block."""

    permission_classes = [IsTechnician]

    @extend_schema(responses={200: OpenApiTypes.OBJECT}, tags=["Technicians"])
    def delete(self, request, pk):
        profile = services.get_or_create_technician_profile(request.user)
        block = get_object_or_404(TechnicianUnavailablePeriod, pk=pk, technician=profile)
        block.delete()
        return success_response(data={"message": "Unavailable block removed."})


@extend_schema(tags=["Technicians"])
class PublicTechnicianListView(generics.ListAPIView):
    """
    Search and filter publicly visible technicians.

    Strictly enforces that ONLY VERIFIED and active technicians appear,
    and only when DIRECT marketplace mode is active.
    """

    permission_classes = [IsDirectMarketplaceActive]
    authentication_classes = []
    serializer_class = PublicTechnicianSerializer
    search_fields = ("user__first_name", "user__last_name", "bio", "services__service__name")

    def get_queryset(self):
        qs = services.public_verified_technicians_queryset()
        params = self.request.query_params

        if category := params.get("category"):
            qs = qs.filter(services__service__category__slug=category, services__is_active=True)
        if service_id := params.get("service"):
            qs = qs.filter(services__service_id=service_id, services__is_active=True)
        if city := params.get("city"):
            qs = qs.filter(service_areas__city__iexact=city, service_areas__is_active=True)
        if district := params.get("district"):
            qs = qs.filter(service_areas__district__iexact=district, service_areas__is_active=True)
        if (available := params.get("is_available")) is not None:
            if available.lower() in {"true", "1"}:
                qs = qs.filter(is_available=True)
            elif available.lower() in {"false", "0"}:
                qs = qs.filter(is_available=False)

        return qs.distinct()


class PublicTechnicianDetailView(APIView):
    """Retrieve a single verified technician's public profile (DIRECT mode only)."""

    permission_classes = [IsDirectMarketplaceActive]
    authentication_classes = []

    @extend_schema(responses={200: PublicTechnicianSerializer}, tags=["Technicians"])
    def get(self, request, pk):
        profile = get_object_or_404(services.public_verified_technicians_queryset(), pk=pk)
        return success_response(
            data=PublicTechnicianSerializer(profile, context={"request": request}).data
        )


class AdminVerificationDecisionView(APIView):
    """Admin-only endpoint to approve, reject, suspend, or reinstate a technician."""

    permission_classes = [IsAdminRole]

    @extend_schema(request=AdminVerificationDecisionSerializer, responses={200: TechnicianOwnProfileSerializer}, tags=["Technicians Admin"])
    def post(self, request, pk):
        profile = get_object_or_404(TechnicianProfile, pk=pk)
        serializer = AdminVerificationDecisionSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        updated = services.admin_transition_verification(
            profile=profile,
            admin_user=request.user,
            new_status=serializer.validated_data["status"],
            reason=serializer.validated_data.get("reason", ""),
        )
        return success_response(
            data=TechnicianOwnProfileSerializer(updated, context={"request": request}).data
        )


class AdminTechnicianIDDocumentView(APIView):
    """Admin-only endpoint to securely access a technician's private identity document."""

    permission_classes = [IsAdminRole]

    @extend_schema(responses={200: OpenApiTypes.BINARY}, tags=["Technicians Admin"])
    def get(self, request, pk):
        profile = get_object_or_404(TechnicianProfile, pk=pk)
        if not profile.id_document:
            raise ServiceError(
                code="DOCUMENT_NOT_FOUND",
                message="No identity document has been uploaded for this technician.",
                status_code=status.HTTP_404_NOT_FOUND,
            )

        content_type, _ = mimetypes.guess_type(profile.id_document.name)
        return FileResponse(
            profile.id_document.open("rb"),
            content_type=content_type or "application/octet-stream",
        )
