"""Common API views, including the system health check."""
from django.conf import settings
from django.db import connection
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import status
from rest_framework.permissions import AllowAny
from rest_framework.views import APIView

from common.business_model import get_platform_configuration
from common.responses import error_response, success_response


class HealthCheckView(APIView):
    """Verify API server and PostgreSQL database availability."""

    permission_classes = [AllowAny]
    authentication_classes = []

    @extend_schema(
        summary="Health check",
        description="Checks API availability and database connectivity.",
        responses={200: OpenApiTypes.OBJECT, 503: OpenApiTypes.OBJECT},
        tags=["System"],
    )
    def get(self, request):
        try:
            with connection.cursor() as cursor:
                cursor.execute("SELECT 1;")
                cursor.fetchone()
        except Exception:
            return error_response(
                code="DATABASE_UNAVAILABLE",
                message="Database connection check failed.",
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            )

        return success_response(
            data={
                "status": "healthy",
                "service": "gharsewa-api",
                "database": "connected",
            }
        )


class PublicConfigView(APIView):
    """Expose non-sensitive platform operating mode and support contact metadata."""

    permission_classes = [AllowAny]
    authentication_classes = []

    @extend_schema(responses={200: OpenApiTypes.OBJECT}, tags=["System"])
    def get(self, request):
        cfg = get_platform_configuration()
        payment_qr_url = None
        if cfg.payment_qr_image:
            payment_qr_url = request.build_absolute_uri(cfg.payment_qr_image.url)
        return success_response(
            data={
                "active_business_model": cfg.active_business_model,
                "managed_services_enabled": cfg.active_business_model == "MANAGED",
                "direct_marketplace_enabled": cfg.active_business_model == "DIRECT",
                "demo_mode_enabled": bool(getattr(settings, "ENABLE_DEMO_PAYMENTS", False)),
                "support_phone": cfg.support_phone,
                "support_whatsapp": cfg.support_whatsapp,
                "payment_instructions": cfg.payment_instructions,
                "payment_qr_url": payment_qr_url,
                "payout_day_of_week": cfg.payout_day_of_week,
                "currency": "NPR",
            }
        )
