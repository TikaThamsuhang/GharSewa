"""Public read-only API views for active service categories and services."""
from django.shortcuts import get_object_or_404
from django.utils.dateparse import parse_datetime
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import generics
from rest_framework.permissions import AllowAny
from rest_framework.views import APIView

from apps.technicians.services import compute_aggregate_service_availability
from common.responses import success_response
from .models import Service, ServiceCategory
from .serializers import (
    ServiceCategoryDetailSerializer,
    ServiceCategorySerializer,
    ServiceSerializer,
)


@extend_schema(tags=["Services"])
class ServiceCategoryListView(generics.ListAPIView):
    """List active service categories ordered for Ghorahi marketplace display."""

    permission_classes = [AllowAny]
    authentication_classes = []
    serializer_class = ServiceCategorySerializer
    queryset = ServiceCategory.objects.filter(is_active=True)
    pagination_class = None

    def list(self, request, *args, **kwargs):
        serializer = self.get_serializer(self.get_queryset(), many=True)
        return success_response(data=serializer.data)


class ServiceCategoryDetailView(APIView):
    """Retrieve a single active service category along with its active services."""

    permission_classes = [AllowAny]
    authentication_classes = []

    @extend_schema(responses={200: ServiceCategoryDetailSerializer}, tags=["Services"])
    def get(self, request, slug: str):
        category = get_object_or_404(ServiceCategory, slug=slug, is_active=True)
        return success_response(
            data=ServiceCategoryDetailSerializer(category, context={"request": request}).data
        )


@extend_schema(tags=["Services"])
class ServiceListView(generics.ListAPIView):
    """List or search active services (both service and parent category must be active)."""

    permission_classes = [AllowAny]
    authentication_classes = []
    serializer_class = ServiceSerializer
    search_fields = ("name", "description", "category__name")

    def get_queryset(self):
        qs = Service.objects.select_related("category").filter(
            is_active=True,
            category__is_active=True,
        )
        category_slug = self.request.query_params.get("category")
        if category_slug:
            qs = qs.filter(category__slug=category_slug)
        return qs


class ServiceDetailView(APIView):
    """Retrieve detail for a single active service."""

    permission_classes = [AllowAny]
    authentication_classes = []

    @extend_schema(responses={200: ServiceSerializer}, tags=["Services"])
    def get(self, request, pk):
        service = get_object_or_404(
            Service.objects.select_related("category"),
            pk=pk,
            is_active=True,
            category__is_active=True,
        )
        return success_response(data=ServiceSerializer(service).data)


class ServiceAggregateAvailabilityView(APIView):
    """Anonymized customer-facing aggregate service availability (no pro PII exposed)."""

    permission_classes = [AllowAny]
    authentication_classes = []

    @extend_schema(responses={200: OpenApiTypes.OBJECT}, tags=["Services"])
    def get(self, request, pk):
        service = get_object_or_404(
            Service.objects.select_related("category"),
            pk=pk,
            is_active=True,
            category__is_active=True,
        )
        city = request.query_params.get("city")
        district = request.query_params.get("district")
        ward_raw = request.query_params.get("ward_number")
        ward_number = int(ward_raw) if ward_raw and ward_raw.isdigit() else None
        dt_raw = request.query_params.get("preferred_datetime")
        target_dt = parse_datetime(dt_raw) if dt_raw else None

        availability = compute_aggregate_service_availability(
            service=service,
            city=city,
            district=district,
            ward_number=ward_number,
            target_dt=target_dt,
        )
        return success_response(data=availability)
