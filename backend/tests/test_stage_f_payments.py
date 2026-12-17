"""Tests for Price Estimate items/units, gated completion flow, and verified Demo online payments."""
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
from apps.payments.models import Payment, PaymentAttempt, PaymentMethod, PaymentStatus
from apps.services.models import Service
from apps.technicians.models import (
    TechnicianProfile,
    TechnicianService,
    TechnicianVerificationStatus,
)

User = get_user_model()


class StageFPriceEstimateAndOnlinePaymentTests(APITestCase):
    """Verify full workflow: Price Estimate -> Work Submitted -> Confirm Work -> Demo Payment -> Completed."""

    def setUp(self):
        call_command("seed_categories")
        self.service = Service.objects.first()

        self.customer = User.objects.create_user(
            phone_number="9841000601",
            password="StrongPassword123!",
            first_name="Sita",
            last_name="Pun",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.other_customer = User.objects.create_user(
            phone_number="9841000602",
            password="StrongPassword123!",
            first_name="Ritu",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.tech_user = User.objects.create_user(
            phone_number="9841000603",
            password="StrongPassword123!",
            first_name="Hari",
            last_name="Oli",
            role=UserRole.TECHNICIAN,
            phone_verified=True,
        )

        self.tech_profile = TechnicianProfile.objects.get(user=self.tech_user)
        self.tech_profile.verification_status = TechnicianVerificationStatus.VERIFIED
        self.tech_profile.save()
        TechnicianService.objects.create(technician=self.tech_profile, service=self.service)

        self.address = Address.objects.create(
            user=self.customer,
            label="Home",
            street_address="Tulsipur Chowk",
            ward_number=15,
            city="Ghorahi",
            district="Dang",
            province="Lumbini",
            is_default=True,
        )

    def _create_approved_in_progress_booking(self) -> Booking:
        booking = Booking.objects.create(
            customer=self.customer,
            technician=self.tech_profile,
            service=self.service,
            address=self.address,
            booking_type=BookingType.QUOTE_REQUIRED,
            problem_name="Kitchen pipe burst",
            status=BookingStatus.ACCEPTED,
            preferred_datetime=timezone.now() + timedelta(days=1),
        )

        # Submit itemized price estimate with unit and empty optional description
        self.client.force_authenticate(user=self.tech_user)
        est_resp = self.client.post(
            reverse("quotations:quotation-list-create", args=[booking.id]),
            {
                "labour_cost": "400.00",
                "additional_cost": "100.00",
                "additional_charge_description": "Emergency travel fee",
                "items": [
                    {
                        "name": "PVC Pipe",
                        "description": "Heavy duty",
                        "quantity": "2",
                        "unit": "pcs",
                        "unit_price": "150.00",
                    },
                    {
                        "name": "Connector",
                        "description": "",
                        "quantity": "3",
                        "unit": "pcs",
                        "unit_price": "50.00",
                    },
                ],
                "description": "",
                "valid_until": (timezone.now() + timedelta(hours=48)).isoformat(),
            },
            format="json",
        )
        self.assertEqual(est_resp.status_code, status.HTTP_201_CREATED)
        q_data = est_resp.json()["data"]
        self.assertEqual(Decimal(q_data["material_cost"]), Decimal("450.00"))
        self.assertEqual(Decimal(q_data["total_amount"]), Decimal("950.00"))
        self.assertEqual(q_data["additional_charge_description"], "Emergency travel fee")
        self.assertEqual(q_data["items"][0]["unit"], "pcs")
        self.assertEqual(q_data["description"], "")

        # Customer approves Price Estimate -> CONFIRMED
        self.client.force_authenticate(user=self.customer)
        app_resp = self.client.post(
            reverse("quotations:quotation-approve", args=[booking.id, q_data["id"]]),
            {},
            format="json",
        )
        self.assertEqual(app_resp.status_code, status.HTTP_200_OK)

        # Technician starts work -> IN_PROGRESS
        self.client.force_authenticate(user=self.tech_user)
        self.assertEqual(
            self.client.post(reverse("bookings:booking-start", args=[booking.id]), {}, format="json").status_code,
            status.HTTP_200_OK,
        )
        booking.refresh_from_db()
        return booking

    @override_settings(ENABLE_DEMO_PAYMENTS=True)
    def test_online_demo_payment_flow_and_idempotency_gates_completion(self):
        booking = self._create_approved_in_progress_booking()

        # Cannot initiate payment before work is submitted & confirmed
        self.client.force_authenticate(user=self.customer)
        early_init = self.client.post(
            reverse("booking-payment-initiate", args=[booking.id]),
            {"payment_method": PaymentMethod.DEMO},
            format="json",
        )
        self.assertEqual(early_init.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(early_init.json()["error"]["code"], "BOOKING_NOT_READY_FOR_PAYMENT")

        # Technician submits work -> WORK_SUBMITTED (NOT COMPLETED!)
        self.client.force_authenticate(user=self.tech_user)
        submit_work = self.client.post(reverse("bookings:booking-complete", args=[booking.id]), {}, format="json")
        self.assertEqual(submit_work.status_code, status.HTTP_200_OK)
        self.assertEqual(submit_work.json()["data"]["status"], BookingStatus.WORK_SUBMITTED)

        # Customer reviews and approves work -> AWAITING_PAYMENT (still NOT COMPLETED!)
        self.client.force_authenticate(user=self.customer)
        confirm_work = self.client.post(
            reverse("bookings:booking-confirm-completion", args=[booking.id]), {}, format="json"
        )
        self.assertEqual(confirm_work.status_code, status.HTTP_200_OK)
        self.assertEqual(confirm_work.json()["data"]["status"], BookingStatus.AWAITING_PAYMENT)

        # Review blocked until payment verified and booking becomes COMPLETED
        review_blocked = self.client.post(
            reverse("booking-review", args=[booking.id]),
            {"rating": 5, "comment": "Too early"},
            format="json",
        )
        self.assertEqual(review_blocked.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(review_blocked.json()["error"]["code"], "BOOKING_NOT_COMPLETED")

        # Config endpoint exposes Demo Mode in dev
        cfg = self.client.get(reverse("payments:payment-config"))
        self.assertEqual(cfg.status_code, status.HTTP_200_OK)
        self.assertTrue(cfg.json()["data"]["demo_mode_enabled"])

        # Other customer cannot pay
        self.client.force_authenticate(user=self.other_customer)
        forbidden_init = self.client.post(
            reverse("booking-payment-initiate", args=[booking.id]),
            {"payment_method": PaymentMethod.DEMO},
            format="json",
        )
        self.assertEqual(forbidden_init.status_code, status.HTTP_403_FORBIDDEN)

        # Customer initiates Demo Payment -> PROCESSING
        self.client.force_authenticate(user=self.customer)
        init_resp = self.client.post(
            reverse("booking-payment-initiate", args=[booking.id]),
            {"payment_method": PaymentMethod.DEMO},
            format="json",
        )
        self.assertEqual(init_resp.status_code, status.HTTP_200_OK)
        tx_ref = init_resp.json()["data"]["transaction_reference"]
        self.assertTrue(tx_ref.startswith("DEMO-"))
        self.assertEqual(init_resp.json()["data"]["status"], PaymentStatus.PROCESSING)
        self.assertTrue(init_resp.json()["data"]["is_demo"])

        # Tampered amount mismatch is rejected even with valid ref
        mismatch_resp = self.client.post(
            reverse("booking-payment-verify", args=[booking.id]),
            {
                "payment_method": PaymentMethod.DEMO,
                "transaction_reference": tx_ref,
                "outcome": "SUCCESS",
                "amount": "1.00",
            },
            format="json",
        )
        self.assertEqual(mismatch_resp.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(mismatch_resp.json()["error"]["code"], "AMOUNT_MISMATCH")

        # Failed demo payment keeps booking AWAITING_PAYMENT
        fail_resp = self.client.post(
            reverse("booking-payment-verify", args=[booking.id]),
            {
                "payment_method": PaymentMethod.DEMO,
                "transaction_reference": tx_ref,
                "outcome": "FAILED",
                "failure_reason": "Simulated card failure",
            },
            format="json",
        )
        self.assertEqual(fail_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(fail_resp.json()["data"]["payment"]["status"], PaymentStatus.FAILED)
        self.assertEqual(fail_resp.json()["data"]["booking"]["status"], BookingStatus.AWAITING_PAYMENT)

        # Cancelled demo payment after retry initiation keeps booking AWAITING_PAYMENT
        init_retry_1 = self.client.post(
            reverse("booking-payment-initiate", args=[booking.id]),
            {"payment_method": PaymentMethod.DEMO},
            format="json",
        )
        tx_ref_cancel = init_retry_1.json()["data"]["transaction_reference"]
        cancel_resp = self.client.post(
            reverse("booking-payment-verify", args=[booking.id]),
            {
                "payment_method": PaymentMethod.DEMO,
                "transaction_reference": tx_ref_cancel,
                "outcome": "CANCELLED",
            },
            format="json",
        )
        self.assertEqual(cancel_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(cancel_resp.json()["data"]["payment"]["status"], PaymentStatus.CANCELLED)
        self.assertEqual(cancel_resp.json()["data"]["booking"]["status"], BookingStatus.AWAITING_PAYMENT)

        # Forged unknown reference cannot succeed
        forged_resp = self.client.post(
            reverse("booking-payment-verify", args=[booking.id]),
            {
                "payment_method": PaymentMethod.DEMO,
                "transaction_reference": "DEMO-FORGED-999",
                "outcome": "SUCCESS",
            },
            format="json",
        )
        self.assertEqual(forged_resp.status_code, status.HTTP_400_BAD_REQUEST)

        # Re-initiate and succeed
        init_retry_2 = self.client.post(
            reverse("booking-payment-initiate", args=[booking.id]),
            {"payment_method": PaymentMethod.DEMO, "idempotency_key": "idem-success-1"},
            format="json",
        )
        tx_ref_ok = init_retry_2.json()["data"]["transaction_reference"]
        ok_resp = self.client.post(
            reverse("booking-payment-verify", args=[booking.id]),
            {
                "payment_method": PaymentMethod.DEMO,
                "transaction_reference": tx_ref_ok,
                "outcome": "SUCCESS",
                "amount": "950.00",
                "currency": "NPR",
                "idempotency_key": "idem-success-1",
            },
            format="json",
        )
        self.assertEqual(ok_resp.status_code, status.HTTP_200_OK)
        self.assertTrue(ok_resp.json()["data"]["newly_verified"])
        self.assertEqual(ok_resp.json()["data"]["payment"]["status"], PaymentStatus.PAID)
        self.assertEqual(ok_resp.json()["data"]["booking"]["status"], BookingStatus.COMPLETED)
        self.assertEqual(ok_resp.json()["data"]["booking"]["payment_summary"]["status"], PaymentStatus.PAID)

        # Duplicate verify/callback is idempotent without duplicate Payment rows
        dup_resp = self.client.post(
            reverse("booking-payment-verify", args=[booking.id]),
            {
                "payment_method": PaymentMethod.DEMO,
                "transaction_reference": tx_ref_ok,
                "outcome": "SUCCESS",
                "idempotency_key": "idem-success-1",
            },
            format="json",
        )
        self.assertEqual(dup_resp.status_code, status.HTTP_200_OK)
        self.assertFalse(dup_resp.json()["data"]["newly_verified"])
        self.assertEqual(Payment.objects.filter(booking=booking).count(), 1)
        self.assertGreaterEqual(PaymentAttempt.objects.filter(booking=booking).count(), 5)

        # Now review is allowed!
        review_ok = self.client.post(
            reverse("booking-review", args=[booking.id]),
            {"rating": 5, "comment": "Great service"},
            format="json",
        )
        self.assertEqual(review_ok.status_code, status.HTTP_201_CREATED)

        # Technician sees payment confirmation on booking detail
        self.client.force_authenticate(user=self.tech_user)
        tech_detail = self.client.get(reverse("bookings:booking-detail", args=[booking.id]))
        self.assertEqual(tech_detail.status_code, status.HTTP_200_OK)
        self.assertEqual(tech_detail.json()["data"]["payment_summary"]["status"], PaymentStatus.PAID)

    @override_settings(ENABLE_DEMO_PAYMENTS=False)
    def test_demo_payment_disabled_in_production_environment(self):
        booking = self._create_approved_in_progress_booking()
        self.client.force_authenticate(user=self.tech_user)
        self.client.post(reverse("bookings:booking-complete", args=[booking.id]), {}, format="json")
        self.client.force_authenticate(user=self.customer)
        self.client.post(reverse("bookings:booking-confirm-completion", args=[booking.id]), {}, format="json")

        cfg = self.client.get(reverse("payments:payment-config"))
        self.assertEqual(cfg.status_code, status.HTTP_200_OK)
        self.assertFalse(cfg.json()["data"]["demo_mode_enabled"])
        self.assertEqual(cfg.json()["data"]["available_methods"], [])

        prod_init = self.client.post(
            reverse("booking-payment-initiate", args=[booking.id]),
            {"payment_method": PaymentMethod.DEMO},
            format="json",
        )
        self.assertEqual(prod_init.status_code, status.HTTP_403_FORBIDDEN)
        self.assertEqual(prod_init.json()["error"]["code"], "DEMO_PAYMENT_DISABLED")
