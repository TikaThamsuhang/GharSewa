"""URL routes for service categories and services."""
from django.urls import path

from .views import (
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
]
