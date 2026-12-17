"""URL routes for service categories and services."""
from django.urls import path

from .views import (
    ServiceAggregateAvailabilityView,
    ServiceCategoryDetailView,
    ServiceCategoryListView,
    ServiceDetailView,
    ServiceListView,
)

app_name = "services"

urlpatterns = [
    path("categories/", ServiceCategoryListView.as_view(), name="category-list"),
    path("categories/<slug:slug>/", ServiceCategoryDetailView.as_view(), name="category-detail"),
    path("", ServiceListView.as_view(), name="service-list"),
    path("<uuid:pk>/", ServiceDetailView.as_view(), name="service-detail"),
    path("<uuid:pk>/availability/", ServiceAggregateAvailabilityView.as_view(), name="service-availability"),
]
