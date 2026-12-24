"""Root URL configuration for GHARSEWA."""
from django.conf import settings
from django.conf.urls.static import static
from django.contrib import admin
from django.urls import include, path
from drf_spectacular.views import SpectacularAPIView, SpectacularSwaggerView

from common.views import HealthCheckView, PublicConfigView
from apps.complaints.views import SubmitBookingComplaintView
from apps.notifications.views import DeviceTokenRegisterView
from apps.payments.views import (
    BookingPaymentDetailView,
    ConfirmCashPaymentView,
    InitiateOnlinePaymentView,
    RefundPaymentView,
    SupportConfirmManualPaymentView,
    SupportRecordDemoPaymentView,
    VerifyOnlinePaymentView,
)
from apps.reviews.views import SubmitBookingReviewView, TechnicianReviewListView

admin.site.site_header = "GHARSEWA Administration"
admin.site.site_title = "GHARSEWA Admin"
admin.site.index_title = "Ghorahi Marketplace Operations"

urlpatterns = [
    path("admin/", admin.site.urls),
    # API v1
    path("api/v1/health/", HealthCheckView.as_view(), name="health-check"),
    path("api/v1/config/", PublicConfigView.as_view(), name="public-config"),
    path("api/v1/auth/device-token/", DeviceTokenRegisterView.as_view(), name="device-token-register"),
    path("api/v1/auth/", include("apps.accounts.urls")),
    path("api/v1/customers/", include("apps.customers.urls")),
    path("api/v1/services/", include("apps.services.urls")),
    path("api/v1/technicians/<uuid:technician_id>/reviews/", TechnicianReviewListView.as_view(), name="technician-reviews"),
    path("api/v1/technicians/", include("apps.technicians.urls")),
    path("api/v1/bookings/<uuid:booking_id>/quotations/", include("apps.quotations.urls")),
    path("api/v1/bookings/<uuid:booking_id>/review/", SubmitBookingReviewView.as_view(), name="booking-review"),
    path("api/v1/bookings/<uuid:booking_id>/complaint/", SubmitBookingComplaintView.as_view(), name="booking-complaint"),
    path("api/v1/bookings/<uuid:booking_id>/payment/", BookingPaymentDetailView.as_view(), name="booking-payment"),
    path("api/v1/bookings/<uuid:booking_id>/payment/initiate/", InitiateOnlinePaymentView.as_view(), name="booking-payment-initiate"),
    path("api/v1/bookings/<uuid:booking_id>/payment/verify/", VerifyOnlinePaymentView.as_view(), name="booking-payment-verify"),
    path("api/v1/bookings/<uuid:booking_id>/payment/record-demo/", SupportRecordDemoPaymentView.as_view(), name="booking-payment-record-demo"),
    path("api/v1/bookings/<uuid:booking_id>/payment/confirm-manual/", SupportConfirmManualPaymentView.as_view(), name="booking-payment-confirm-manual"),
    path("api/v1/bookings/<uuid:booking_id>/payment/confirm-cash/", ConfirmCashPaymentView.as_view(), name="booking-confirm-cash"),
    path("api/v1/bookings/<uuid:booking_id>/payment/refund/", RefundPaymentView.as_view(), name="booking-payment-refund"),
    path("api/v1/bookings/", include("apps.bookings.urls")),
    path("api/v1/complaints/", include("apps.complaints.urls")),
    path("api/v1/payments/", include("apps.payments.urls")),
    path("api/v1/notifications/", include("apps.notifications.urls")),
    path("api/v1/admin/", include("apps.admin_ops.urls")),
    # API Schema & Docs
    path("api/v1/schema/", SpectacularAPIView.as_view(), name="schema"),
    path("api/v1/docs/", SpectacularSwaggerView.as_view(url_name="schema"), name="swagger-ui"),
]

if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
