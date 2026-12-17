"""URL routes for the dedicated GHARSEWA Admin Portal API."""
from django.urls import path

from .views import (
    AdminAuditLogListView,
    AdminCategoryDetailView,
    AdminCategoryListCreateView,
    AdminPlatformConfigView,
    AdminQuotationListView,
    AdminReviewListView,
    AdminServiceDetailView,
    AdminServiceListCreateView,
    AdminStatsView,
    AdminSupportUserCreateView,
    AdminTechnicianListView,
    AdminToggleReviewVisibilityView,
    AdminToggleUserActiveView,
    AdminUserListView,
    AdminVerificationLogListView,
)

app_name = "admin_ops"

urlpatterns = [
    path("stats/", AdminStatsView.as_view(), name="stats"),
    path("config/", AdminPlatformConfigView.as_view(), name="platform-config"),
    path("support-users/", AdminSupportUserCreateView.as_view(), name="support-user-create"),
    path("users/", AdminUserListView.as_view(), name="user-list"),
    path("users/<uuid:pk>/toggle-active/", AdminToggleUserActiveView.as_view(), name="user-toggle-active"),
    path("technicians/", AdminTechnicianListView.as_view(), name="technician-list"),
    path("categories/", AdminCategoryListCreateView.as_view(), name="category-list-create"),
    path("categories/<uuid:pk>/", AdminCategoryDetailView.as_view(), name="category-detail"),
    path("services/", AdminServiceListCreateView.as_view(), name="service-list-create"),
    path("services/<uuid:pk>/", AdminServiceDetailView.as_view(), name="service-detail"),
    path("quotations/", AdminQuotationListView.as_view(), name="quotation-list"),
    path("reviews/", AdminReviewListView.as_view(), name="review-list"),
    path("reviews/<uuid:pk>/toggle-visibility/", AdminToggleReviewVisibilityView.as_view(), name="review-toggle-visibility"),
    path("audit-logs/", AdminAuditLogListView.as_view(), name="audit-logs"),
    path("verification-logs/", AdminVerificationLogListView.as_view(), name="verification-logs"),
]
