"""Automated tests for Stage E: reviews, complaints, cash payments/idempotency, and notifications."""
from datetime import timedelta
from decimal import Decimal

from django.contrib.auth import get_user_model
from django.core.management import call_command
from django.test import override_settings
from django.urls import reverse
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APITestCase

from apps.accounts.models import UserRole
from apps.bookings.models import Booking, BookingStatus, BookingType
from apps.customers.models import Address
from apps.notifications.models import DevicePlatform, DeviceToken, Notification
from apps.payments.models import Payment, PaymentStatus
from apps.services.models import Service
from apps.technicians.models import (
    TechnicianProfile,
    TechnicianService,
    TechnicianVerificationStatus,
)

User = get_user_model()


@override_settings(ACTIVE_BUSINESS_MODEL="DIRECT")
class StageETests(APITestCase):
    """End-to-end verification for reviews, complaints, payments, and notifications."""

    def setUp(self):
        call_command("seed_categories")
        self.service = Service.objects.first()

        self.customer_a = User.objects.create_user(
            phone_number="9841000401",
            password="StrongPassword123!",
            first_name="Kiran",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.customer_b = User.objects.create_user(
            phone_number="9841000402",
            password="StrongPassword123!",
            first_name="Nisha",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.tech_user = User.objects.create_user(
            phone_number="9841000403",
            password="StrongPassword123!",
            first_name="Dipak",
            role=UserRole.TECHNICIAN,
            phone_verified=True,
        )
        self.admin = User.objects.create_superuser(
            phone_number="9841000499",
            password="AdminPassword123!",
        )

        self.tech_profile = TechnicianProfile.objects.get(user=self.tech_user)
        self.tech_profile.verification_status = TechnicianVerificationStatus.VERIFIED
        self.tech_profile.save()
        TechnicianService.objects.create(technician=self.tech_profile, service=self.service)

        self.addr_a = Address.objects.create(
            user=self.customer_a,
            label="Home",
            street_address="Ghorahi-15",
            is_default=True,
        )

    def _create_confirmed_booking(self, final_price=Decimal("1500.00"), mark_completed=False, customer_confirm=False):
        booking = Booking.objects.create(
            customer=self.customer_a,
            technician=self.tech_profile,
            service=self.service,
            address=self.addr_a,
            booking_type=BookingType.QUOTE_REQUIRED,
            description="Fix wiring",
            preferred_datetime=timezone.now() + timedelta(days=1),
            status=BookingStatus.COMPLETED if mark_completed else BookingStatus.CONFIRMED,
            final_price=final_price,
            confirmed_datetime=timezone.now(),
            technician_completed_at=timezone.now() if mark_completed else None,
            customer_confirmed_at=timezone.now() if customer_confirm else None,
        )
        return booking

    def test_review_rules_and_technician_rating_recalculation(self):
        # Cannot review before completion confirmation
        unconfirmed_booking = self._create_confirmed_booking(mark_completed=True, customer_confirm=False)
        self.client.force_authenticate(user=self.customer_a)
        blocked = self.client.post(
            reverse("booking-review", args=[unconfirmed_booking.id]),
            {"rating": 5, "comment": "Too early"},
            format="json",
        )
        self.assertEqual(blocked.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(blocked.json()["error"]["code"], "BOOKING_NOT_COMPLETED")

        # Confirmed completed bookings update technician average_rating accurately
        b1 = self._create_confirmed_booking(mark_completed=True, customer_confirm=True)
        b2 = self._create_confirmed_booking(mark_completed=True, customer_confirm=True)

        # Unrelated customer cannot review
        self.client.force_authenticate(user=self.customer_b)
        self.assertEqual(
            self.client.post(reverse("booking-review", args=[b1.id]), {"rating": 1}, format="json").status_code,
            status.HTTP_403_FORBIDDEN,
        )

        self.client.force_authenticate(user=self.customer_a)
        r1 = self.client.post(
            reverse("booking-review", args=[b1.id]),
            {"rating": 5, "comment": "Very punctual and clean work."},
            format="json",
        )
        self.assertEqual(r1.status_code, status.HTTP_201_CREATED)

        # Duplicate review on same booking rejected
        dup = self.client.post(
            reverse("booking-review", args=[b1.id]),
            {"rating": 4},
            format="json",
        )
        self.assertEqual(dup.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(dup.json()["error"]["code"], "REVIEW_ALREADY_EXISTS")

        r2 = self.client.post(
            reverse("booking-review", args=[b2.id]),
            {"rating": 4, "comment": "Good service."},
            format="json",
        )
        self.assertEqual(r2.status_code, status.HTTP_201_CREATED)

        self.tech_profile.refresh_from_db()
        self.assertEqual(self.tech_profile.total_reviews, 2)
        self.assertEqual(self.tech_profile.average_rating, Decimal("4.50"))

        # Public technician reviews endpoint returns both visible reviews
        self.client.force_authenticate(user=None)
        pub_reviews = self.client.get(reverse("technician-reviews", args=[self.tech_profile.id]))
        self.assertEqual(pub_reviews.status_code, status.HTTP_200_OK)
        self.assertEqual(pub_reviews.json()["meta"]["count"], 2)

    def test_complaint_submission_isolation_and_admin_resolution(self):
        booking = self._create_confirmed_booking(mark_completed=True, customer_confirm=True)

        # Unrelated customer cannot complain about Customer A's booking
        self.client.force_authenticate(user=self.customer_b)
        self.assertEqual(
            self.client.post(
                reverse("booking-complaint", args=[booking.id]),
                {"subject": "Fake", "description": "Not my booking"},
                format="json",
            ).status_code,
            status.HTTP_403_FORBIDDEN,
        )

        self.client.force_authenticate(user=self.customer_a)
        comp_resp = self.client.post(
            reverse("booking-complaint", args=[booking.id]),
            {"subject": "Late arrival", "description": "Arrived 2 hours late without notice."},
            format="json",
        )
        self.assertEqual(comp_resp.status_code, status.HTTP_201_CREATED)
        comp_id = comp_resp.json()["data"]["id"]

        # Customer B cannot view Customer A's complaint
        self.client.force_authenticate(user=self.customer_b)
        self.assertEqual(
            self.client.get(reverse("complaints:complaint-detail", args=[comp_id])).status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # Customer A cannot resolve their own complaint
        self.client.force_authenticate(user=self.customer_a)
        self.assertEqual(
            self.client.post(
                reverse("complaints:complaint-resolve", args=[comp_id]),
                {"status": "RESOLVED", "resolution_note": "Self resolve"},
                format="json",
            ).status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # Admin resolves complaint -> customer receives notification
        self.client.force_authenticate(user=self.admin)
        resolve_resp = self.client.post(
            reverse("complaints:complaint-resolve", args=[comp_id]),
            {"status": "RESOLVED", "resolution_note": "Spoke with technician and issued warning."},
            format="json",
        )
        self.assertEqual(resolve_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(resolve_resp.json()["data"]["status"], "RESOLVED")
        self.assertTrue(
            Notification.objects.filter(
                user=self.customer_a,
                reference_id=comp_id,
                notification_type="COMPLAINT_RESOLVED",
            ).exists()
        )

    def test_cash_payment_confirmation_and_idempotency_protection(self):
        b1 = self._create_confirmed_booking(final_price=Decimal("1850.00"), mark_completed=True, customer_confirm=True)
        b2 = self._create_confirmed_booking(final_price=Decimal("900.00"), mark_completed=True, customer_confirm=True)

        confirm_url_1 = reverse("booking-confirm-cash", args=[b1.id])
        confirm_url_2 = reverse("booking-confirm-cash", args=[b2.id])

        # Non-admin cannot confirm payment
        self.client.force_authenticate(user=self.customer_a)
        self.assertEqual(self.client.post(confirm_url_1, {}, format="json").status_code, status.HTTP_403_FORBIDDEN)

        # Admin confirms cash payment with idempotency key
        self.client.force_authenticate(user=self.admin)
        first_confirm = self.client.post(
            confirm_url_1,
            {"notes": "Paid cash on site", "idempotency_key": "cash-b1-001"},
            format="json",
        )
        self.assertEqual(first_confirm.status_code, status.HTTP_201_CREATED)
        self.assertEqual(first_confirm.json()["data"]["status"], PaymentStatus.PAID)
        self.assertEqual(Decimal(first_confirm.json()["data"]["amount"]), Decimal("1850.00"))

        # Replaying exact same idempotency_key returns 200 idempotently without creating duplicate
        replay = self.client.post(
            confirm_url_1,
            {"notes": "Paid cash on site", "idempotency_key": "cash-b1-001"},
            format="json",
        )
        self.assertEqual(replay.status_code, status.HTTP_200_OK)
        self.assertEqual(Payment.objects.filter(booking=b1).count(), 1)

        # Second confirmation attempt with a different key is rejected cleanly
        double_pay = self.client.post(
            confirm_url_1,
            {"notes": "Duplicate attempt", "idempotency_key": "cash-b1-002"},
            format="json",
        )
        self.assertEqual(double_pay.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(double_pay.json()["error"]["code"], "PAYMENT_ALREADY_CONFIRMED")

        # Reusing key on another booking is rejected
        cross_key = self.client.post(
            confirm_url_2,
            {"idempotency_key": "cash-b1-001"},
            format="json",
        )
        self.assertEqual(cross_key.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(cross_key.json()["error"]["code"], "DUPLICATE_IDEMPOTENCY_KEY")

        # Technician sees earnings record; unrelated Customer B does not
        self.client.force_authenticate(user=self.tech_user)
        tech_payments = self.client.get(reverse("payments:payment-list"))
        self.assertEqual(tech_payments.json()["meta"]["count"], 1)

        self.client.force_authenticate(user=self.customer_b)
        b_payments = self.client.get(reverse("payments:payment-list"))
        self.assertEqual(b_payments.json()["meta"]["count"], 0)

    def test_device_tokens_and_notification_isolation(self):
        # Register FCM token for Customer A, then reassign when Customer B logs in on same device
        self.client.force_authenticate(user=self.customer_a)
        reg_tok = self.client.post(
            reverse("device-token-register"),
            {"fcm_token": "fcm-device-token-xyz", "platform": DevicePlatform.ANDROID},
            format="json",
        )
        self.assertEqual(reg_tok.status_code, status.HTTP_200_OK)

        self.client.force_authenticate(user=self.customer_b)
        self.client.post(
            reverse("device-token-register"),
            {"fcm_token": "fcm-device-token-xyz", "platform": DevicePlatform.ANDROID},
            format="json",
        )
        self.assertEqual(DeviceToken.objects.get(fcm_token="fcm-device-token-xyz").user_id, self.customer_b.id)

        # Trigger booking creation notification for technician
        self.client.force_authenticate(user=self.customer_a)
        self.client.post(
            reverse("bookings:booking-list-create"),
            {
                "technician_id": str(self.tech_profile.id),
                "service_id": str(self.service.id),
                "address_id": str(self.addr_a.id),
                "booking_type": BookingType.QUOTE_REQUIRED,
                "description": "Tap leak",
                "preferred_datetime": (timezone.now() + timedelta(days=1)).isoformat(),
            },
            format="json",
        )

        # Technician sees notification, Customer B cannot mark it read
        self.client.force_authenticate(user=self.tech_user)
        notif_list = self.client.get(reverse("notifications:notification-list"))
        self.assertGreaterEqual(notif_list.json()["meta"]["count"], 1)
        notif_id = notif_list.json()["data"][0]["id"]

        self.client.force_authenticate(user=self.customer_b)
        self.assertEqual(
            self.client.post(reverse("notifications:notification-read", args=[notif_id]), {}, format="json").status_code,
            status.HTTP_404_NOT_FOUND,
        )

        self.client.force_authenticate(user=self.tech_user)
        read_resp = self.client.post(
            reverse("notifications:notification-read", args=[notif_id]), {}, format="json"
        )
        self.assertEqual(read_resp.status_code, status.HTTP_200_OK)
        self.assertTrue(read_resp.json()["data"]["is_read"])

        read_all = self.client.post(reverse("notifications:notification-read-all"), {}, format="json")
        self.assertEqual(read_all.status_code, status.HTTP_200_OK)
