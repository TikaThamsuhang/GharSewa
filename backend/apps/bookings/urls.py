"""URL routes for bookings."""
from django.urls import path

from .views import (
    AcceptBookingView,
    ApproveDirectAgreementView,
    BookingAttachmentUploadView,
    BookingDetailView,
    BookingHistoryView,
    BookingListCreateView,
    CancelBookingView,
    CompleteInspectionView,
    CompleteWorkView,
    ConfirmCompletionView,
    DisputeBookingView,
    ProposeDirectAgreementView,
    RejectBookingView,
    ResolveDisputeView,
    ScheduleInspectionView,
    StartWorkView,
)

app_name = "bookings"

urlpatterns = [
    path("", BookingListCreateView.as_view(), name="booking-list-create"),
    path("<uuid:pk>/", BookingDetailView.as_view(), name="booking-detail"),
    path("<uuid:pk>/history/", BookingHistoryView.as_view(), name="booking-history"),
    path("<uuid:pk>/accept/", AcceptBookingView.as_view(), name="booking-accept"),
    path("<uuid:pk>/reject/", RejectBookingView.as_view(), name="booking-reject"),
    path("<uuid:pk>/schedule-inspection/", ScheduleInspectionView.as_view(), name="booking-schedule-inspection"),
    path("<uuid:pk>/complete-inspection/", CompleteInspectionView.as_view(), name="booking-complete-inspection"),
    path("<uuid:pk>/direct-agreement/propose/", ProposeDirectAgreementView.as_view(), name="booking-direct-propose"),
    path("<uuid:pk>/direct-agreement/approve/", ApproveDirectAgreementView.as_view(), name="booking-direct-approve"),
    path("<uuid:pk>/start/", StartWorkView.as_view(), name="booking-start"),
    path("<uuid:pk>/complete/", CompleteWorkView.as_view(), name="booking-complete"),
    path("<uuid:pk>/confirm-completion/", ConfirmCompletionView.as_view(), name="booking-confirm-completion"),
    path("<uuid:pk>/cancel/", CancelBookingView.as_view(), name="booking-cancel"),
    path("<uuid:pk>/dispute/", DisputeBookingView.as_view(), name="booking-dispute"),
    path("<uuid:pk>/resolve-dispute/", ResolveDisputeView.as_view(), name="booking-resolve-dispute"),
    path("<uuid:pk>/attachments/", BookingAttachmentUploadView.as_view(), name="booking-attachments"),
]
