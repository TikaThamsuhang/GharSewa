"""URL routes for customer profile and addresses."""
from django.urls import path

from .views import AddressDetailView, AddressListCreateView, CustomerProfileView

app_name = "customers"

urlpatterns = [
    path("profile/", CustomerProfileView.as_view(), name="profile"),
    path("addresses/", AddressListCreateView.as_view(), name="address-list"),
    path("addresses/<uuid:pk>/", AddressDetailView.as_view(), name="address-detail"),
]
