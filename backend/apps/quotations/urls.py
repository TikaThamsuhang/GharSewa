"""URL routes for booking quotations."""
from django.urls import path

from .views import (
    ApproveQuotationView,
    BookingQuotationDetailView,
    BookingQuotationListCreateView,
    RejectQuotationView,
)

app_name = "quotations"

urlpatterns = [
    path("", BookingQuotationListCreateView.as_view(), name="quotation-list-create"),
    path("<uuid:pk>/", BookingQuotationDetailView.as_view(), name="quotation-detail"),
    path("<uuid:pk>/approve/", ApproveQuotationView.as_view(), name="quotation-approve"),
    path("<uuid:pk>/reject/", RejectQuotationView.as_view(), name="quotation-reject"),
]
