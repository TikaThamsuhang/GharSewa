"""URL routes for payment records, configuration, earnings, and weekly payouts."""
from django.urls import path

from .views import (
    AdminFinancialSummaryView,
    AdminPayoutListGenerateView,
    AdminPayoutMarkFailedView,
    AdminPayoutMarkPaidView,
    AdminPayoutProcessView,
    PaymentConfigView,
    PaymentListView,
    TechnicianOwnEarningsView,
    TechnicianOwnPayoutListView,
    TechnicianPayoutMethodListCreateView,
)

app_name = "payments"

urlpatterns = [
    path("", PaymentListView.as_view(), name="payment-list"),
    path("config/", PaymentConfigView.as_view(), name="payment-config"),
    path("technician/earnings/", TechnicianOwnEarningsView.as_view(), name="technician-earnings"),
    path("technician/payouts/", TechnicianOwnPayoutListView.as_view(), name="technician-payouts"),
    path("technician/payout-methods/", TechnicianPayoutMethodListCreateView.as_view(), name="technician-payout-methods"),
    path("admin/financial-summary/", AdminFinancialSummaryView.as_view(), name="admin-financial-summary"),
    path("admin/payouts/", AdminPayoutListGenerateView.as_view(), name="admin-payouts"),
    path("admin/payouts/<uuid:pk>/process/", AdminPayoutProcessView.as_view(), name="admin-payout-process"),
    path("admin/payouts/<uuid:pk>/mark-paid/", AdminPayoutMarkPaidView.as_view(), name="admin-payout-mark-paid"),
    path("admin/payouts/<uuid:pk>/mark-failed/", AdminPayoutMarkFailedView.as_view(), name="admin-payout-mark-failed"),
]
