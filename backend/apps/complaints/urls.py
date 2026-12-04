"""URL routes for complaints."""
from django.urls import path

from .views import (
    AdminResolveComplaintView,
    ComplaintDetailView,
    ComplaintListView,
)

app_name = "complaints"

urlpatterns = [
    path("", ComplaintListView.as_view(), name="complaint-list"),
    path("<uuid:pk>/", ComplaintDetailView.as_view(), name="complaint-detail"),
    path("<uuid:pk>/resolve/", AdminResolveComplaintView.as_view(), name="complaint-resolve"),
]
