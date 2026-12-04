"""API views for submitting booking reviews and listing technician reviews."""
from django.shortcuts import get_object_or_404
from drf_spectacular.utils import extend_schema
from rest_framework import generics, status
from rest_framework.permissions import AllowAny
from rest_framework.views import APIView

from apps.bookings.models import Booking
from apps.technicians.services import public_verified_technicians_queryset
from common.permissions import IsCustomer
from common.responses import success_response
from . import services
from .models import Review
from .serializers import ReviewCreateSerializer, ReviewSerializer


class SubmitBookingReviewView(APIView):
    """Customer submits a 1-5 star review after confirming booking completion."""

    permission_classes = [IsCustomer]

    @extend_schema(request=ReviewCreateSerializer, responses={201: ReviewSerializer}, tags=["Reviews"])
    def post(self, request, booking_id):
        booking = get_object_or_404(
            Booking.objects.select_related("customer", "technician__user"),
            pk=booking_id,
        )
        serializer = ReviewCreateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        review = services.submit_review(
            booking=booking,
            customer_user=request.user,
            **serializer.validated_data,
        )
        return success_response(
            data=ReviewSerializer(review).data,
            status_code=status.HTTP_201_CREATED,
        )


@extend_schema(tags=["Reviews"])
class TechnicianReviewListView(generics.ListAPIView):
    """Publicly list visible reviews for a verified technician."""

    permission_classes = [AllowAny]
    authentication_classes = []
    serializer_class = ReviewSerializer

    def get_queryset(self):
        if getattr(self, "swagger_fake_view", False):
            return Review.objects.none()
        technician = get_object_or_404(
            public_verified_technicians_queryset(),
            pk=self.kwargs["technician_id"],
        )
        return Review.objects.select_related("customer").filter(
            technician=technician,
            is_visible=True,
        )
