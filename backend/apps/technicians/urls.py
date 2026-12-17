"""URL routes for technician profiles, verification, services, areas, and public search."""
from django.urls import path

from .views import (
    AdminTechnicianIDDocumentView,
    AdminVerificationDecisionView,
    PublicTechnicianDetailView,
    PublicTechnicianListView,
    TechnicianAreaDetailView,
    TechnicianAreaListCreateView,
    TechnicianOwnProfileView,
    TechnicianServiceDetailView,
    TechnicianServiceListCreateView,
    TechnicianUnavailablePeriodDetailView,
    TechnicianUnavailablePeriodListCreateView,
    TechnicianVerificationLogsView,
    TechnicianVerificationSubmitView,
    TechnicianWorkingScheduleListUpsertView,
)

app_name = "technicians"

urlpatterns = [
    # Self-management (Technician role)
    path("profile/", TechnicianOwnProfileView.as_view(), name="own-profile"),
    path("verification/", TechnicianVerificationSubmitView.as_view(), name="submit-verification"),
    path("verification/logs/", TechnicianVerificationLogsView.as_view(), name="verification-logs"),
    path("services/", TechnicianServiceListCreateView.as_view(), name="own-service-list"),
    path("services/<uuid:pk>/", TechnicianServiceDetailView.as_view(), name="own-service-detail"),
    path("areas/", TechnicianAreaListCreateView.as_view(), name="own-area-list"),
    path("areas/<uuid:pk>/", TechnicianAreaDetailView.as_view(), name="own-area-detail"),
    path("schedules/", TechnicianWorkingScheduleListUpsertView.as_view(), name="own-schedule-list"),
    path("unavailable-periods/", TechnicianUnavailablePeriodListCreateView.as_view(), name="own-unavailable-list"),
    path("unavailable-periods/<uuid:pk>/", TechnicianUnavailablePeriodDetailView.as_view(), name="own-unavailable-detail"),
    # Public discovery (strictly VERIFIED technicians)
    path("", PublicTechnicianListView.as_view(), name="public-list"),
    path("<uuid:pk>/public/", PublicTechnicianDetailView.as_view(), name="public-detail"),
    # Admin-only verification & private ID document access
    path("<uuid:pk>/verification-decision/", AdminVerificationDecisionView.as_view(), name="admin-decision"),
    path("<uuid:pk>/id-document/", AdminTechnicianIDDocumentView.as_view(), name="admin-id-document"),
]
