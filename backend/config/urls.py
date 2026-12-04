"""Root URL configuration for GHARSEWA."""
from django.conf import settings
from django.conf.urls.static import static
from django.contrib import admin
from django.urls import include, path
from drf_spectacular.views import SpectacularAPIView, SpectacularSwaggerView

from common.views import HealthCheckView

admin.site.site_header = "GHARSEWA Administration"
admin.site.site_title = "GHARSEWA Admin"
admin.site.index_title = "Ghorahi Marketplace Operations"

urlpatterns = [
    path("admin/", admin.site.urls),
    # API v1
    path("api/v1/health/", HealthCheckView.as_view(), name="health-check"),
    path("api/v1/auth/", include("apps.accounts.urls")),
    path("api/v1/customers/", include("apps.customers.urls")),
    path("api/v1/services/", include("apps.services.urls")),
    path("api/v1/technicians/", include("apps.technicians.urls")),
    path("api/v1/bookings/<uuid:booking_id>/quotations/", include("apps.quotations.urls")),
    path("api/v1/bookings/", include("apps.bookings.urls")),
    # API Schema & Docs
    path("api/v1/schema/", SpectacularAPIView.as_view(), name="schema"),
    path("api/v1/docs/", SpectacularSwaggerView.as_view(url_name="schema"), name="swagger-ui"),
]

if settings.DEBUG:
    urlpatterns += static(settings.MEDIA_URL, document_root=settings.MEDIA_ROOT)
