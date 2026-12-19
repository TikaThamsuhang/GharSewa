"""Admin-only API views backing the dedicated GHARSEWA Admin Portal."""
from django.shortcuts import get_object_or_404
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import generics, status
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.views import APIView

from apps.accounts.models import User
from apps.quotations.models import Quotation
from apps.reviews.models import Review
from apps.services.models import Service, ServiceCategory
from apps.technicians.models import TechnicianProfile, TechnicianVerificationLog
from common.business_model import get_platform_configuration
from common.permissions import IsAdminRole
from common.responses import success_response
from . import services
from .models import AdminAuditLog
from .serializers import (
    AdminAuditLogSerializer,
    AdminCategorySerializer,
    AdminCategoryWriteSerializer,
    AdminCreateSupportUserSerializer,
    AdminPlatformConfigSerializer,
    AdminPlatformConfigUpdateSerializer,
    AdminQuotationSerializer,
    AdminReviewSerializer,
    AdminServiceSerializer,
    AdminServiceWriteSerializer,
    AdminTechnicianSerializer,
    AdminToggleReviewSerializer,
    AdminToggleUserActiveSerializer,
    AdminUserSerializer,
    AdminVerificationLogSerializer,
)


class AdminStatsView(APIView):
    """Operational summary statistics for the Admin Portal dashboard."""

    permission_classes = [IsAdminRole]

    @extend_schema(responses={200: OpenApiTypes.OBJECT}, tags=["Admin Portal"])
    def get(self, request):
        return success_response(data=services.get_operational_stats())


@extend_schema(tags=["Admin Portal"])
class AdminUserListView(generics.ListAPIView):
    permission_classes = [IsAdminRole]
    serializer_class = AdminUserSerializer
    search_fields = ("phone_number", "email", "first_name", "last_name")

    def get_queryset(self):
        qs = User.objects.all().order_by("-created_at")
        if role := self.request.query_params.get("role"):
            qs = qs.filter(role=role)
        if (is_active := self.request.query_params.get("is_active")) is not None:
            if is_active.lower() in {"true", "1"}:
                qs = qs.filter(is_active=True)
            elif is_active.lower() in {"false", "0"}:
                qs = qs.filter(is_active=False)
        return qs


class AdminToggleUserActiveView(APIView):
    permission_classes = [IsAdminRole]

    @extend_schema(request=AdminToggleUserActiveSerializer, responses={200: AdminUserSerializer}, tags=["Admin Portal"])
    def post(self, request, pk):
        target = get_object_or_404(User, pk=pk)
        serializer = AdminToggleUserActiveSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        updated = services.toggle_user_active(
            target_user=target,
            admin_user=request.user,
            is_active=serializer.validated_data["is_active"],
            reason=serializer.validated_data.get("reason", ""),
        )
        return success_response(data=AdminUserSerializer(updated).data)


@extend_schema(tags=["Admin Portal"])
class AdminTechnicianListView(generics.ListAPIView):
    permission_classes = [IsAdminRole]
    serializer_class = AdminTechnicianSerializer
    search_fields = ("user__phone_number", "user__first_name", "user__last_name", "id_document_number")

    def get_queryset(self):
        qs = TechnicianProfile.objects.select_related("user").prefetch_related(
            "services__service__category",
            "service_areas",
        )
        if status_param := self.request.query_params.get("verification_status"):
            qs = qs.filter(verification_status=status_param)
        return qs


@extend_schema(tags=["Admin Portal"])
class AdminCategoryListCreateView(generics.ListAPIView):
    permission_classes = [IsAdminRole]
    serializer_class = AdminCategorySerializer
    queryset = ServiceCategory.objects.all().order_by("display_order", "name")
    pagination_class = None

    def list(self, request, *args, **kwargs):
        return success_response(data=self.get_serializer(self.get_queryset(), many=True).data)

    @extend_schema(request=AdminCategoryWriteSerializer, responses={201: AdminCategorySerializer}, tags=["Admin Portal"])
    def post(self, request):
        serializer = AdminCategoryWriteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        cat = services.create_category(admin_user=request.user, **serializer.validated_data)
        return success_response(
            data=AdminCategorySerializer(cat).data,
            status_code=status.HTTP_201_CREATED,
        )


class AdminCategoryDetailView(APIView):
    permission_classes = [IsAdminRole]

    @extend_schema(request=AdminCategoryWriteSerializer, responses={200: AdminCategorySerializer}, tags=["Admin Portal"])
    def patch(self, request, pk):
        category = get_object_or_404(ServiceCategory, pk=pk)
        serializer = AdminCategoryWriteSerializer(data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        updated = services.update_category(
            category=category,
            admin_user=request.user,
            **serializer.validated_data,
        )
        return success_response(data=AdminCategorySerializer(updated).data)


@extend_schema(tags=["Admin Portal"])
class AdminServiceListCreateView(generics.ListAPIView):
    permission_classes = [IsAdminRole]
    serializer_class = AdminServiceSerializer
    search_fields = ("name", "description", "category__name")

    def get_queryset(self):
        qs = Service.objects.select_related("category").all()
        if cat_id := self.request.query_params.get("category_id"):
            qs = qs.filter(category_id=cat_id)
        return qs

    @extend_schema(request=AdminServiceWriteSerializer, responses={201: AdminServiceSerializer}, tags=["Admin Portal"])
    def post(self, request):
        serializer = AdminServiceWriteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        svc = services.create_service(admin_user=request.user, **serializer.validated_data)
        return success_response(
            data=AdminServiceSerializer(svc).data,
            status_code=status.HTTP_201_CREATED,
        )


class AdminServiceDetailView(APIView):
    permission_classes = [IsAdminRole]

    @extend_schema(request=AdminServiceWriteSerializer, responses={200: AdminServiceSerializer}, tags=["Admin Portal"])
    def patch(self, request, pk):
        svc = get_object_or_404(Service, pk=pk)
        serializer = AdminServiceWriteSerializer(data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        updated = services.update_service(
            service=svc,
            admin_user=request.user,
            **serializer.validated_data,
        )
        return success_response(data=AdminServiceSerializer(updated).data)


@extend_schema(tags=["Admin Portal"])
class AdminQuotationListView(generics.ListAPIView):
    permission_classes = [IsAdminRole]
    serializer_class = AdminQuotationSerializer

    def get_queryset(self):
        qs = Quotation.objects.select_related(
            "booking__customer",
            "booking__service",
            "technician__user",
        ).order_by("-created_at")
        if status_param := self.request.query_params.get("status"):
            qs = qs.filter(status=status_param)
        return qs


@extend_schema(tags=["Admin Portal"])
class AdminReviewListView(generics.ListAPIView):
    permission_classes = [IsAdminRole]
    serializer_class = AdminReviewSerializer

    def get_queryset(self):
        qs = Review.objects.select_related(
            "customer",
            "technician__user",
            "booking__service",
        ).order_by("-created_at")
        if (vis := self.request.query_params.get("is_visible")) is not None:
            if vis.lower() in {"true", "1"}:
                qs = qs.filter(is_visible=True)
            elif vis.lower() in {"false", "0"}:
                qs = qs.filter(is_visible=False)
        return qs


class AdminToggleReviewVisibilityView(APIView):
    permission_classes = [IsAdminRole]

    @extend_schema(request=AdminToggleReviewSerializer, responses={200: AdminReviewSerializer}, tags=["Admin Portal"])
    def post(self, request, pk):
        review = get_object_or_404(Review.objects.select_related("technician"), pk=pk)
        serializer = AdminToggleReviewSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        updated = services.toggle_review_visibility(
            review=review,
            admin_user=request.user,
            is_visible=serializer.validated_data["is_visible"],
            reason=serializer.validated_data.get("reason", ""),
        )
        return success_response(data=AdminReviewSerializer(updated).data)


@extend_schema(tags=["Admin Portal"])
class AdminAuditLogListView(generics.ListAPIView):
    permission_classes = [IsAdminRole]
    serializer_class = AdminAuditLogSerializer
    queryset = AdminAuditLog.objects.select_related("actor").all()


@extend_schema(tags=["Admin Portal"])
class AdminVerificationLogListView(generics.ListAPIView):
    permission_classes = [IsAdminRole]
    serializer_class = AdminVerificationLogSerializer
    queryset = TechnicianVerificationLog.objects.select_related("actor", "technician__user").all()


class AdminPlatformConfigView(APIView):
    """Admin-only endpoint to inspect or change the active business model & commission configuration."""

    permission_classes = [IsAdminRole]
    parser_classes = [JSONParser, MultiPartParser, FormParser]

    @extend_schema(responses={200: AdminPlatformConfigSerializer}, tags=["Admin Portal"])
    def get(self, request):
        cfg = get_platform_configuration()
        return success_response(data=AdminPlatformConfigSerializer(cfg, context={"request": request}).data)

    @extend_schema(request=AdminPlatformConfigUpdateSerializer, responses={200: AdminPlatformConfigSerializer}, tags=["Admin Portal"])
    def patch(self, request):
        serializer = AdminPlatformConfigUpdateSerializer(data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        updated = services.update_platform_configuration(
            admin_user=request.user,
            **serializer.validated_data,
        )
        return success_response(data=AdminPlatformConfigSerializer(updated, context={"request": request}).data)


class AdminSupportUserCreateView(APIView):
    """Admin-only endpoint to provision Customer Support staff accounts."""

    permission_classes = [IsAdminRole]

    @extend_schema(request=AdminCreateSupportUserSerializer, responses={201: AdminUserSerializer}, tags=["Admin Portal"])
    def post(self, request):
        serializer = AdminCreateSupportUserSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        user = services.create_support_user(
            admin_user=request.user,
            **serializer.validated_data,
        )
        return success_response(
            data=AdminUserSerializer(user).data,
            status_code=status.HTTP_201_CREATED,
        )
