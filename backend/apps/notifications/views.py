"""API views for notification centre and FCM device token registration."""
from django.shortcuts import get_object_or_404
from drf_spectacular.types import OpenApiTypes
from drf_spectacular.utils import extend_schema
from rest_framework import generics
from rest_framework.permissions import IsAuthenticated
from rest_framework.views import APIView

from common.responses import success_response
from . import services
from .models import Notification
from .serializers import (
    DeviceTokenRegisterSerializer,
    DeviceTokenSerializer,
    NotificationSerializer,
)


@extend_schema(tags=["Notifications"])
class NotificationListView(generics.ListAPIView):
    """List notifications belonging to the authenticated user."""

    permission_classes = [IsAuthenticated]
    serializer_class = NotificationSerializer

    def get_queryset(self):
        if getattr(self, "swagger_fake_view", False) or not self.request.user.is_authenticated:
            return Notification.objects.none()
        qs = Notification.objects.filter(user=self.request.user)
        if (is_read := self.request.query_params.get("is_read")) is not None:
            if is_read.lower() in {"true", "1"}:
                qs = qs.filter(is_read=True)
            elif is_read.lower() in {"false", "0"}:
                qs = qs.filter(is_read=False)
        return qs


class MarkNotificationReadView(APIView):
    """Mark one of the authenticated user's notifications as read."""

    permission_classes = [IsAuthenticated]

    @extend_schema(request=None, responses={200: NotificationSerializer}, tags=["Notifications"])
    def post(self, request, pk):
        notification = get_object_or_404(Notification, pk=pk, user=request.user)
        updated = services.mark_notification_read(notification=notification)
        return success_response(data=NotificationSerializer(updated).data)


class MarkAllNotificationsReadView(APIView):
    """Mark all unread notifications for the authenticated user as read."""

    permission_classes = [IsAuthenticated]

    @extend_schema(request=None, responses={200: OpenApiTypes.OBJECT}, tags=["Notifications"])
    def post(self, request):
        updated_count = services.mark_all_notifications_read(user=request.user)
        return success_response(data={"marked_read": updated_count})


class DeviceTokenRegisterView(APIView):
    """Register or update an FCM device token for push notifications."""

    permission_classes = [IsAuthenticated]

    @extend_schema(request=DeviceTokenRegisterSerializer, responses={200: DeviceTokenSerializer}, tags=["Auth"])
    def post(self, request):
        serializer = DeviceTokenRegisterSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        token_obj = services.register_device_token(
            user=request.user,
            **serializer.validated_data,
        )
        return success_response(data=DeviceTokenSerializer(token_obj).data)
