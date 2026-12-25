"""End-to-end verification of GHARSEWA Managed Services Phases 3–9."""
from datetime import time, timedelta
from decimal import Decimal
import io

from PIL import Image

from django.contrib.auth import get_user_model
from django.core.files.uploadedfile import SimpleUploadedFile
from django.core.management import call_command
from django.test import override_settings
from django.urls import reverse
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APITestCase

from apps.accounts.models import UserRole
from apps.bookings.models import AttachmentType, Booking, BookingBusinessModel, BookingStatus, BookingType
from apps.customers.models import Address
from apps.payments.models import (
    EarningStatus,
    PaymentStatus,
    PayoutMethodType,
    PayoutStatus,
    TechnicianEarning,
    TechnicianPayout,
    TechnicianPayoutItem,
)
from apps.services.models import Service
from apps.technicians.models import (
    TechnicianProfile,
    TechnicianService,
    TechnicianServiceArea,
    TechnicianUnavailablePeriod,
    TechnicianVerificationStatus,
    TechnicianWorkingSchedule,
)

User = get_user_model()


@override_settings(ACTIVE_BUSINESS_MODEL="MANAGED", ENABLE_DEMO_PAYMENTS=True)
class ManagedServicesEndToEndTests(APITestCase):
    """Comprehensive tests for Managed lifecycle, privacy, availability, 5% commission, and Monday payouts."""

    def setUp(self):
        call_command("seed_categories")
        self.service = Service.objects.first()

        self.admin = User.objects.create_superuser(
            phone_number="9841000899",
            password="AdminPassword123!",
        )
        self.support = User.objects.create_user(
            phone_number="9841000890",
            password="SupportPassword123!",
            first_name="Anjana",
            last_name="Support",
            role=UserRole.CUSTOMER_SUPPORT,
            phone_verified=True,
        )
        self.customer = User.objects.create_user(
            phone_number="9841000801",
            password="StrongPassword123!",
            first_name="Sita",
            last_name="Pun",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.tech_a_user = User.objects.create_user(
            phone_number="9841000802",
            password="StrongPassword123!",
            first_name="Hari",
            last_name="Oli",
            role=UserRole.TECHNICIAN,
            phone_verified=True,
        )
        self.tech_b_user = User.objects.create_user(
            phone_number="9841000803",
            password="StrongPassword123!",
            first_name="Kamal",
            last_name="Tharu",
            role=UserRole.TECHNICIAN,
            phone_verified=True,
        )

        self.tech_a = TechnicianProfile.objects.get(user=self.tech_a_user)
        self.tech_b = TechnicianProfile.objects.get(user=self.tech_b_user)
        for tech in (self.tech_a, self.tech_b):
            tech.verification_status = TechnicianVerificationStatus.VERIFIED
            tech.is_available = True
            tech.save()
            TechnicianService.objects.create(technician=tech, service=self.service)
            TechnicianServiceArea.objects.create(technician=tech, city="Ghorahi", district="Dang", ward_number=15)

        self.address = Address.objects.create(
            user=self.customer,
            label="Home",
            street_address="Secret Ward 15 House 42",
            ward_number=15,
            city="Ghorahi",
            district="Dang",
            province="Lumbini",
            latitude=Decimal("28.042200"),
            longitude=Decimal("82.487200"),
            is_default=True,
        )

    def _dummy_photo(self, name="after.jpg"):
        buf = io.BytesIO()
        Image.new("RGB", (10, 10), color=(20, 120, 200)).save(buf, format="JPEG")
        return SimpleUploadedFile(name, buf.getvalue(), content_type="image/jpeg")

    def test_aggregate_availability_and_full_19_step_managed_lifecycle_with_weekly_payout(self):
        # 1. Aggregate availability respects schedules & unavailable periods without exposing pro names
        avail_url = reverse("services:service-availability", args=[self.service.id])
        avail_2 = self.client.get(avail_url, {"city": "Ghorahi", "district": "Dang", "ward_number": 15})
        self.assertEqual(avail_2.status_code, status.HTTP_200_OK)
        self.assertEqual(avail_2.json()["data"]["availability_status"], "AVAILABLE")
        self.assertNotIn("Hari", avail_2.content.decode())

        # Technician B adds working schedule marking today non-working + Technician A sets leave
        self.client.force_authenticate(user=self.tech_b_user)
        now_local = timezone.localtime(timezone.now())
        sched_resp = self.client.post(
            reverse("technicians:own-schedule-list"),
            {
                "day_of_week": now_local.weekday(),
                "is_working": False,
                "start_time": "09:00:00",
                "end_time": "17:00:00",
            },
            format="json",
        )
        self.assertEqual(sched_resp.status_code, status.HTTP_200_OK)

        target_iso = (timezone.now() + timedelta(minutes=15)).isoformat()
        avail_1 = self.client.get(avail_url, {"city": "Ghorahi", "preferred_datetime": target_iso})
        self.assertEqual(avail_1.json()["data"]["availability_status"], "LIMITED")

        TechnicianUnavailablePeriod.objects.create(
            technician=self.tech_a,
            start_datetime=timezone.now() - timedelta(hours=1),
            end_datetime=timezone.now() + timedelta(hours=3),
            reason="Personal leave",
        )
        avail_0 = self.client.get(avail_url, {"city": "Ghorahi", "preferred_datetime": target_iso})
        self.assertEqual(avail_0.json()["data"]["availability_status"], "UNAVAILABLE")
        self.tech_a.unavailable_periods.all().delete()

        # 2. Direct technician selection rejected in MANAGED mode
        self.client.force_authenticate(user=self.customer)
        direct_blocked = self.client.post(
            reverse("bookings:booking-list-create"),
            {
                "technician_id": str(self.tech_a.id),
                "service_id": str(self.service.id),
                "address_id": str(self.address.id),
                "booking_type": BookingType.QUOTE_REQUIRED,
                "problem_name": "Tap leaking",
            },
            format="json",
        )
        self.assertEqual(direct_blocked.status_code, status.HTTP_403_FORBIDDEN)

        # 3. Customer creates Managed request without technician
        create_resp = self.client.post(
            reverse("bookings:booking-list-create"),
            {
                "service_id": str(self.service.id),
                "address_id": str(self.address.id),
                "booking_type": BookingType.QUOTE_REQUIRED,
                "problem_name": "Bathroom pipe leak",
                "description": "Water leaking behind sink",
                "urgency": "HIGH",
                "service_latitude": "28.042200",
                "service_longitude": "82.487200",
                "location_landmark": "Near Ghorahi Buspark",
            },
            format="json",
        )
        self.assertEqual(create_resp.status_code, status.HTTP_201_CREATED)
        b_data = create_resp.json()["data"]
        booking_id = b_data["id"]
        self.assertEqual(b_data["business_model"], BookingBusinessModel.MANAGED)
        self.assertEqual(b_data["status"], BookingStatus.REQUESTED)
        self.assertIsNone(b_data["technician_id"])

        # 4. Support views queue & checks eligible technicians
        self.client.force_authenticate(user=self.support)
        dash = self.client.get(reverse("bookings:booking-support-dashboard"))
        self.assertEqual(dash.status_code, status.HTTP_200_OK)
        self.assertEqual(dash.json()["data"]["requested"], 1)

        elig = self.client.get(reverse("bookings:booking-eligible-technicians", args=[booking_id]))
        self.assertEqual(elig.status_code, status.HTTP_200_OK)
        self.assertEqual(len(elig.json()["data"]), 2)

        # Assign Tech A -> Customer sees anonymized label; Tech A pre-acceptance has masked exact street/coords
        assign_resp = self.client.post(
            reverse("bookings:booking-assign-technician", args=[booking_id]),
            {"technician_id": str(self.tech_a.id), "note": "Nearest plumber"},
            format="json",
        )
        self.assertEqual(assign_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(assign_resp.json()["data"]["status"], BookingStatus.TECHNICIAN_ASSIGNED)

        self.client.force_authenticate(user=self.customer)
        cust_view = self.client.get(reverse("bookings:booking-detail", args=[booking_id])).json()["data"]
        self.assertEqual(cust_view["technician_name"], "GHARSEWA Assigned Technician")
        self.assertIsNone(cust_view["technician_id"])
        self.assertEqual(cust_view["technician_phone"], "")

        self.client.force_authenticate(user=self.tech_a_user)
        pre_accept_tech = self.client.get(reverse("bookings:booking-detail", args=[booking_id])).json()["data"]
        self.assertIsNone(pre_accept_tech["service_latitude"])
        self.assertNotIn("House 42", pre_accept_tech["address"]["street_address"])
        self.assertEqual(pre_accept_tech["customer_phone"], "")

        # Tech B (unassigned) cannot view booking at all
        self.client.force_authenticate(user=self.tech_b_user)
        self.assertEqual(
            self.client.get(reverse("bookings:booking-detail", args=[booking_id])).status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # Tech A accepts -> exact address revealed (phone remains Support-only)
        self.client.force_authenticate(user=self.tech_a_user)
        acc = self.client.post(reverse("bookings:booking-accept", args=[booking_id]), {}, format="json")
        self.assertEqual(acc.status_code, status.HTTP_200_OK)
        self.assertEqual(acc.json()["data"]["status"], BookingStatus.TECHNICIAN_ACCEPTED)
        self.assertEqual(acc.json()["data"]["address"]["street_address"], "Secret Ward 15 House 42")
        self.assertEqual(acc.json()["data"]["customer_phone"], "")

        # 5. Tech A submits draft Price Estimate (hidden from customer until Support reviews & dispatches)
        est = self.client.post(
            reverse("quotations:quotation-list-create", args=[booking_id]),
            {
                "labour_cost": "1000.00",
                "items": [{"name": "PVC Joint", "quantity": 2, "unit": "pcs", "unit_price": "500.00"}],
                "terms_and_conditions": "Includes 30-day fitting warranty",
                "valid_until": (timezone.now() + timedelta(hours=48)).isoformat(),
            },
            format="json",
        )
        self.assertEqual(est.status_code, status.HTTP_201_CREATED)
        q_id = est.json()["data"]["id"]
        self.assertEqual(est.json()["data"]["status"], "DRAFT")
        self.assertEqual(Decimal(est.json()["data"]["total_amount"]), Decimal("2000.00"))

        self.client.force_authenticate(user=self.customer)
        self.assertEqual(
            len(self.client.get(reverse("quotations:quotation-list-create", args=[booking_id])).json()["data"]),
            0,
        )

        # Support sends estimate to customer -> Customer approves -> Support confirms appointment
        self.client.force_authenticate(user=self.support)
        send_q = self.client.post(reverse("quotations:quotation-send", args=[booking_id, q_id]), {}, format="json")
        self.assertEqual(send_q.status_code, status.HTTP_200_OK)
        self.assertEqual(send_q.json()["data"]["status"], "PENDING")

        self.client.force_authenticate(user=self.customer)
        app_q = self.client.post(
            reverse("quotations:quotation-approve", args=[booking_id, q_id]),
            {"approval_channel": "APP"},
            format="json",
        )
        self.assertEqual(app_q.status_code, status.HTTP_200_OK)
        self.assertEqual(app_q.json()["data"]["approval_channel"], "APP")

        self.client.force_authenticate(user=self.support)
        appt = self.client.post(
            reverse("bookings:booking-confirm-appointment", args=[booking_id]),
            {"scheduled_appointment_at": (timezone.now() + timedelta(hours=4)).isoformat()},
            format="json",
        )
        self.assertEqual(appt.status_code, status.HTTP_200_OK)
        self.assertIsNotNone(appt.json()["data"]["appointment_confirmed_at"])

        # 6. Technician starts work & uploads optional AFTER_PHOTO before completing
        self.client.force_authenticate(user=self.tech_a_user)
        self.assertEqual(
            self.client.post(reverse("bookings:booking-start", args=[booking_id]), {}, format="json").status_code,
            status.HTTP_200_OK,
        )

        self.assertEqual(
            self.client.post(
                reverse("bookings:booking-attachments", args=[booking_id]),
                {"file": self._dummy_photo(), "attachment_type": AttachmentType.AFTER_PHOTO},
                format="multipart",
            ).status_code,
            status.HTTP_201_CREATED,
        )
        sub_work = self.client.post(reverse("bookings:booking-complete", args=[booking_id]), {}, format="json")
        self.assertEqual(sub_work.json()["data"]["status"], BookingStatus.WORK_SUBMITTED)

        # 7. Customer confirms work -> AWAITING_PAYMENT -> Online Demo Payment -> COMPLETED & 5% Earning
        self.client.force_authenticate(user=self.customer)
        self.assertEqual(
            self.client.post(reverse("bookings:booking-confirm-completion", args=[booking_id]), {}, format="json").json()["data"]["status"],
            BookingStatus.AWAITING_PAYMENT,
        )
        init_pay = self.client.post(
            reverse("booking-payment-initiate", args=[booking_id]),
            {"payment_method": "DEMO"},
            format="json",
        )
        tx_ref = init_pay.json()["data"]["transaction_reference"]
        ver_pay = self.client.post(
            reverse("booking-payment-verify", args=[booking_id]),
            {"payment_method": "DEMO", "transaction_reference": tx_ref, "outcome": "SUCCESS"},
            format="json",
        )
        self.assertEqual(ver_pay.status_code, status.HTTP_200_OK)
        self.assertEqual(ver_pay.json()["data"]["booking"]["status"], BookingStatus.COMPLETED)

        # Verify 5% commission calculation: NPR 2000 -> 100 commission, 1900 net
        earning = TechnicianEarning.objects.get(booking_id=booking_id)
        self.assertEqual(earning.gross_amount, Decimal("2000.00"))
        self.assertEqual(earning.commission_rate_percent, Decimal("5.00"))
        self.assertEqual(earning.commission_amount, Decimal("100.00"))
        self.assertEqual(earning.net_earning, Decimal("1900.00"))
        self.assertEqual(earning.status, EarningStatus.AVAILABLE)

        # 8. Technician saves eSewa payout method, views earnings, Support cannot generate/authorize payouts
        self.client.force_authenticate(user=self.tech_a_user)
        pm = self.client.post(
            reverse("payments:technician-payout-methods"),
            {
                "method_type": PayoutMethodType.ESEWA,
                "account_holder_name": "Hari Oli",
                "wallet_number": "9841000802",
            },
            format="json",
        )
        self.assertEqual(pm.status_code, status.HTTP_201_CREATED)

        earn_resp = self.client.get(reverse("payments:technician-earnings")).json()["data"]
        self.assertEqual(earn_resp["summary"]["available_earnings_npr"], "1900.00")

        # Support blocked from generating or marking payouts PAID
        self.client.force_authenticate(user=self.support)
        self.assertEqual(
            self.client.post(reverse("payments:admin-payouts"), {"include_current_week": True}, format="json").status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # Admin generates weekly payout batch (include_current_week=True for immediate Monday test)
        self.client.force_authenticate(user=self.admin)
        gen = self.client.post(reverse("payments:admin-payouts"), {"include_current_week": True}, format="json")
        self.assertEqual(gen.status_code, status.HTTP_201_CREATED)
        payout_id = gen.json()["data"][0]["id"]
        self.assertEqual(Decimal(gen.json()["data"][0]["net_payable_amount"]), Decimal("1900.00"))

        # Test failed transfer -> retry -> paid (no duplicate earnings, no double payout)
        fail_p = self.client.post(
            reverse("payments:admin-payout-mark-failed", args=[payout_id]),
            {"failure_reason": "Wallet timeout"},
            format="json",
        )
        self.assertEqual(fail_p.status_code, status.HTTP_200_OK)
        self.assertEqual(fail_p.json()["data"]["status"], PayoutStatus.FAILED)
        earning.refresh_from_db()
        self.assertEqual(earning.status, EarningStatus.AVAILABLE)

        # Re-process and pay with mandatory transaction reference
        self.assertEqual(
            self.client.post(reverse("payments:admin-payout-process", args=[payout_id]), {}, format="json").status_code,
            status.HTTP_200_OK,
        )
        no_ref_pay = self.client.post(
            reverse("payments:admin-payout-mark-paid", args=[payout_id]),
            {"transaction_reference": ""},
            format="json",
        )
        self.assertEqual(no_ref_pay.status_code, status.HTTP_400_BAD_REQUEST)

        paid_p = self.client.post(
            reverse("payments:admin-payout-mark-paid", args=[payout_id]),
            {"transaction_reference": "ESEWA-TXN-7788"},
            format="json",
        )
        self.assertEqual(paid_p.status_code, status.HTTP_200_OK)
        self.assertEqual(paid_p.json()["data"]["status"], PayoutStatus.PAID)
        earning.refresh_from_db()
        self.assertEqual(earning.status, EarningStatus.PAID)
        self.assertEqual(TechnicianPayoutItem.objects.filter(earning=earning, is_active=True).count(), 1)

        # Re-generating weekly payout yields 0 batches (earning already paid!)
        gen_again = self.client.post(reverse("payments:admin-payouts"), {"include_current_week": True}, format="json")
        self.assertEqual(len(gen_again.json()["data"]), 0)

        # Admin financial summary verifies numbers
        fin = self.client.get(reverse("payments:admin-financial-summary")).json()["data"]
        self.assertEqual(fin["total_customer_payments_npr"], "2000.00")
        self.assertEqual(fin["total_gharsewa_commission_npr"], "100.00")
        self.assertEqual(fin["payouts"]["paid_npr"], "1900.00")

    def test_support_manual_booking_reassignment_revocation_inspection_hold_refund(self):
        # Unregistered phone numbers must be rejected and must not auto-create accounts
        self.client.force_authenticate(user=self.support)
        unreg = self.client.post(
            reverse("bookings:booking-support-create"),
            {
                "customer_phone": "9841000855",
                "customer_first_name": "Bimala",
                "service_id": str(self.service.id),
                "street_address": "New Road Ghorahi",
                "ward_number": 14,
                "source_channel": "WHATSAPP",
            },
            format="json",
        )
        self.assertEqual(unreg.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(unreg.json()["error"]["code"], "CUSTOMER_NOT_REGISTERED")
        self.assertFalse(User.objects.filter(phone_number="+9779841000855").exists())

        # Non-customer phone numbers (e.g. technician) must also be rejected
        non_cust = self.client.post(
            reverse("bookings:booking-support-create"),
            {
                "customer_phone": self.tech_a_user.phone_number,
                "service_id": str(self.service.id),
                "street_address": "New Road Ghorahi",
                "source_channel": "WHATSAPP",
            },
            format="json",
        )
        self.assertEqual(non_cust.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(non_cust.json()["error"]["code"], "INVALID_CUSTOMER_ACCOUNT")

        # Register the customer first, then Support creates the Phone/WhatsApp booking
        User.objects.create_user(
            phone_number="9841000855",
            password="StrongPassword123!",
            first_name="Bimala",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )

        # 1. Support creates a Phone/WhatsApp Inspection-First booking with disclosed inspection fee
        sup_create = self.client.post(
            reverse("bookings:booking-support-create"),
            {
                "customer_phone": "9841000855",
                "customer_first_name": "Bimala",
                "service_id": str(self.service.id),
                "street_address": "New Road Ghorahi",
                "ward_number": 14,
                "source_channel": "WHATSAPP",
                "booking_type": BookingType.INSPECTION_FIRST,
                "problem_name": "Water motor noise",
                "inspection_fee": "200.00",
            },
            format="json",
        )
        self.assertEqual(sup_create.status_code, status.HTTP_201_CREATED)
        b_id = sup_create.json()["data"]["id"]

        # Assign Tech A -> Tech A declines -> Support assigns Tech B -> Tech B accepts -> Replace with Tech A revokes Tech B
        self.client.post(
            reverse("bookings:booking-assign-technician", args=[b_id]),
            {"technician_id": str(self.tech_a.id)},
            format="json",
        )
        self.client.force_authenticate(user=self.tech_a_user)
        dec = self.client.post(
            reverse("bookings:booking-reject", args=[b_id]),
            {"reason": "Busy on emergency repair"},
            format="json",
        )
        self.assertEqual(dec.json()["data"]["status"], BookingStatus.TECHNICIAN_DECLINED)
        self.assertEqual(self.client.get(reverse("bookings:booking-detail", args=[b_id])).status_code, status.HTTP_403_FORBIDDEN)

        self.client.force_authenticate(user=self.support)
        self.client.post(
            reverse("bookings:booking-assign-technician", args=[b_id]),
            {"technician_id": str(self.tech_b.id)},
            format="json",
        )
        self.client.force_authenticate(user=self.tech_b_user)
        self.client.post(reverse("bookings:booking-accept", args=[b_id]), {}, format="json")

        # Reassign from Tech B back to Tech A -> Tech B loses access immediately
        self.client.force_authenticate(user=self.support)
        self.client.post(
            reverse("bookings:booking-assign-technician", args=[b_id]),
            {"technician_id": str(self.tech_a.id), "replacement_reason": "Tech B delayed in traffic"},
            format="json",
        )
        self.client.force_authenticate(user=self.tech_b_user)
        self.assertEqual(self.client.get(reverse("bookings:booking-detail", args=[b_id])).status_code, status.HTTP_403_FORBIDDEN)

        self.client.force_authenticate(user=self.tech_a_user)
        self.client.post(reverse("bookings:booking-accept", args=[b_id]), {}, format="json")

        # Inspection blocked until inspection fee approved
        sched_blocked = self.client.post(
            reverse("bookings:booking-schedule-inspection", args=[b_id]),
            {"inspection_scheduled_at": (timezone.now() + timedelta(hours=3)).isoformat()},
            format="json",
        )
        self.assertEqual(sched_blocked.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(sched_blocked.json()["error"]["code"], "INSPECTION_FEE_APPROVAL_REQUIRED")

        self.client.force_authenticate(user=self.support)
        self.assertEqual(
            self.client.post(reverse("bookings:booking-approve-inspection-fee", args=[b_id]), {}, format="json").status_code,
            status.HTTP_200_OK,
        )
        self.assertEqual(
            self.client.post(
                reverse("bookings:booking-schedule-inspection", args=[b_id]),
                {"inspection_scheduled_at": (timezone.now() + timedelta(hours=3)).isoformat()},
                format="json",
            ).status_code,
            status.HTTP_200_OK,
        )

        # Place on Hold -> Resume -> Complete Inspection -> Estimate -> Support records WhatsApp approval -> Paid -> Admin Refund reverses earning
        self.assertEqual(
            self.client.post(reverse("bookings:booking-hold", args=[b_id]), {"reason": "Customer travelling"}, format="json").json()["data"]["status"],
            BookingStatus.ON_HOLD,
        )
        self.assertEqual(
            self.client.post(reverse("bookings:booking-resume", args=[b_id]), {}, format="json").json()["data"]["status"],
            BookingStatus.INSPECTION_SCHEDULED,
        )
        self.assertEqual(
            self.client.post(
                reverse("bookings:booking-complete-inspection", args=[b_id]),
                {"inspection_notes": "Capacitor burnt out"},
                format="json",
            ).status_code,
            status.HTTP_200_OK,
        )
        q_resp = self.client.post(
            reverse("quotations:quotation-list-create", args=[b_id]),
            {
                "labour_cost": "500.00",
                "items": [{"name": "Motor Capacitor", "quantity": 1, "unit_price": "1000.00"}],
                "send_immediately": True,
                "valid_until": (timezone.now() + timedelta(hours=24)).isoformat(),
            },
            format="json",
        )
        q_id = q_resp.json()["data"]["id"]
        app_wa = self.client.post(
            reverse("quotations:quotation-approve", args=[b_id, q_id]),
            {"approval_channel": "WHATSAPP", "approval_note": "Customer confirmed on WhatsApp"},
            format="json",
        )
        self.assertEqual(app_wa.json()["data"]["approval_channel"], "WHATSAPP")

        # Complete -> Confirm -> Pay -> Refund by Admin reverses earning
        self.client.force_authenticate(user=self.tech_a_user)
        self.client.post(reverse("bookings:booking-start", args=[b_id]), {}, format="json")
        self.client.post(
            reverse("bookings:booking-attachments", args=[b_id]),
            {"file": self._dummy_photo(), "attachment_type": AttachmentType.AFTER_PHOTO},
            format="multipart",
        )
        self.client.post(reverse("bookings:booking-complete", args=[b_id]), {}, format="json")

        cust_user = User.objects.get(phone_number="+9779841000855")
        self.client.force_authenticate(user=cust_user)
        self.client.post(reverse("bookings:booking-confirm-completion", args=[b_id]), {}, format="json")
        tx = self.client.post(
            reverse("booking-payment-initiate", args=[b_id]),
            {"payment_method": "DEMO"},
            format="json",
        ).json()["data"]["transaction_reference"]
        self.client.post(
            reverse("booking-payment-verify", args=[b_id]),
            {"payment_method": "DEMO", "transaction_reference": tx, "outcome": "SUCCESS"},
            format="json",
        )

        # Support CANNOT issue refunds or resolve disputes; Admin CAN
        self.client.force_authenticate(user=self.support)
        self.assertEqual(
            self.client.post(
                reverse("booking-payment-refund", args=[b_id]),
                {"reason": "Support cannot refund"},
                format="json",
            ).status_code,
            status.HTTP_403_FORBIDDEN,
        )

        self.client.force_authenticate(user=self.admin)
        refund_resp = self.client.post(
            reverse("booking-payment-refund", args=[b_id]),
            {"reason": "Service failure"},
            format="json",
        )
        self.assertEqual(refund_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(Booking.objects.get(pk=b_id).status, BookingStatus.REFUND_REQUIRED)
        self.assertEqual(TechnicianEarning.objects.get(booking_id=b_id).status, EarningStatus.REVERSED)

    def test_support_ownership_communication_log_and_simulated_demo_methods(self):
        support_two = User.objects.create_user(
            phone_number="9841000812",
            password="StrongPassword123!",
            first_name="Nita",
            last_name="Support",
            role=UserRole.CUSTOMER_SUPPORT,
            phone_verified=True,
        )

        # Register customer first, then Support 1 creates a SUPPORT_CREATED booking & owns it
        User.objects.create_user(
            phone_number="9841000866",
            password="StrongPassword123!",
            first_name="Bimal",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.client.force_authenticate(user=self.support)
        created = self.client.post(
            reverse("bookings:booking-support-create"),
            {
                "customer_phone": "9841000866",
                "customer_first_name": "Bimal",
                "service_id": str(self.service.id),
                "street_address": "Nayabazar 14",
                "source_channel": "SUPPORT_CREATED",
                "problem_name": "MCB keeps tripping",
            },
            format="json",
        )
        self.assertEqual(created.status_code, status.HTTP_201_CREATED)
        b_id = created.json()["data"]["id"]

        # Log official WhatsApp communication outcome
        note_resp = self.client.post(
            reverse("bookings:booking-support-note", args=[b_id]),
            {
                "channel": "WHATSAPP",
                "party": "CUSTOMER",
                "summary": "Clarified issue photo & landmark",
                "notes": "Yellow gate near Chowk",
            },
            format="json",
        )
        self.assertEqual(note_resp.status_code, status.HTTP_201_CREATED)
        self.assertIn("[WHATSAPP -> CUSTOMER]", note_resp.json()["data"]["note"])

        # Support 2 cannot silently edit while Support 1 owns it (409), must claim with takeover=True
        self.client.force_authenticate(user=support_two)
        conflict_edit = self.client.patch(
            reverse("bookings:booking-support-edit", args=[b_id]),
            {"problem_name": "Changed by someone else"},
            format="json",
        )
        self.assertEqual(conflict_edit.status_code, status.HTTP_409_CONFLICT)

        claim_takeover = self.client.post(
            reverse("bookings:booking-support-claim", args=[b_id]),
            {"takeover": True, "note": "Shift handover"},
            format="json",
        )
        self.assertEqual(claim_takeover.status_code, status.HTTP_200_OK)

        # Support can record customer complaint on phone, while Admin resolves it
        comp = self.client.post(
            reverse("booking-complaint", args=[b_id]),
            {"subject": "Delayed callback", "description": "Customer called back"},
            format="json",
        )
        self.assertEqual(comp.status_code, status.HTTP_201_CREATED)

        # Payment config lists simulated eSewa / Khalti / Bank Transfer / Demo in dev mode
        cust_user = User.objects.get(phone_number="+9779841000866")
        self.client.force_authenticate(user=cust_user)
        cfg = self.client.get(reverse("payments:payment-config")).json()["data"]
        codes = {m["code"] for m in cfg["available_methods"]}
        self.assertTrue({"ESEWA", "KHALTI", "BANK_TRANSFER", "DEMO"}.issubset(codes))

        # Assign, accept, quote, send, approve, start, after_photo, complete, confirm -> simulate ESEWA demo
        self.client.force_authenticate(user=support_two)
        self.client.post(
            reverse("bookings:booking-assign-technician", args=[b_id]),
            {"technician_id": str(self.tech_a.id)},
            format="json",
        )
        self.client.force_authenticate(user=self.tech_a_user)
        self.client.post(reverse("bookings:booking-accept", args=[b_id]), {}, format="json")
        q = self.client.post(
            reverse("quotations:quotation-list-create", args=[b_id]),
            {
                "labour_cost": "1000.00",
                "material_cost": "0.00",
                "additional_cost": "0.00",
                "valid_until": (timezone.now() + timedelta(days=2)).isoformat(),
            },
            format="json",
        ).json()["data"]["id"]
        self.client.force_authenticate(user=support_two)
        self.client.post(reverse("quotations:quotation-send", args=[b_id, q]), {}, format="json")
        self.client.force_authenticate(user=cust_user)
        self.client.post(reverse("quotations:quotation-approve", args=[b_id, q]), {}, format="json")
        self.client.force_authenticate(user=self.tech_a_user)
        self.client.post(reverse("bookings:booking-start", args=[b_id]), {}, format="json")
        self.client.post(
            reverse("bookings:booking-attachments", args=[b_id]),
            {"file": self._dummy_photo(), "attachment_type": AttachmentType.AFTER_PHOTO},
            format="multipart",
        )
        self.client.post(reverse("bookings:booking-complete", args=[b_id]), {}, format="json")
        self.client.force_authenticate(user=cust_user)
        self.client.post(reverse("bookings:booking-confirm-completion", args=[b_id]), {}, format="json")

        init_esewa = self.client.post(
            reverse("booking-payment-initiate", args=[b_id]),
            {"payment_method": "ESEWA"},
            format="json",
        )
        self.assertEqual(init_esewa.status_code, status.HTTP_200_OK)
        self.assertTrue(init_esewa.json()["data"]["is_demo"])
        tx = init_esewa.json()["data"]["transaction_reference"]
        self.assertTrue(tx.startswith("DEMO-ESEWA-"))

        # Blocked in production (ENABLE_DEMO_PAYMENTS=False)
        with override_settings(ENABLE_DEMO_PAYMENTS=False):
            prod_block = self.client.post(
                reverse("booking-payment-verify", args=[b_id]),
                {"payment_method": "ESEWA", "transaction_reference": tx, "outcome": "SUCCESS"},
                format="json",
            )
            self.assertEqual(prod_block.status_code, status.HTTP_503_SERVICE_UNAVAILABLE)

        ok_esewa = self.client.post(
            reverse("booking-payment-verify", args=[b_id]),
            {"payment_method": "ESEWA", "transaction_reference": tx, "outcome": "SUCCESS"},
            format="json",
        )
        self.assertEqual(ok_esewa.status_code, status.HTTP_200_OK)
        self.assertEqual(ok_esewa.json()["data"]["payment"]["status"], PaymentStatus.PAID)
        self.assertTrue(ok_esewa.json()["data"]["payment"]["is_demo"])
        self.assertEqual(Booking.objects.get(pk=b_id).status, BookingStatus.COMPLETED)

    def test_seed_demo_data_command_is_idempotent(self):
        call_command("seed_demo_data")
        first_booking_count = Booking.objects.count()
        first_earning_count = TechnicianEarning.objects.count()
        first_payout_count = TechnicianPayout.objects.count()
        self.assertGreaterEqual(first_booking_count, 4)
        self.assertGreaterEqual(first_earning_count, 1)
        self.assertGreaterEqual(first_payout_count, 1)

        # Running a second time creates zero duplicates
        call_command("seed_demo_data")
        self.assertEqual(Booking.objects.count(), first_booking_count)
        self.assertEqual(TechnicianEarning.objects.count(), first_earning_count)
        self.assertEqual(TechnicianPayout.objects.count(), first_payout_count)

    def test_customer_web_booking_records_web_source_channel(self):
        self.client.force_authenticate(user=self.customer)
        resp = self.client.post(
            reverse("bookings:booking-list-create"),
            {
                "service_id": str(self.service.id),
                "address_id": str(self.address.id),
                "booking_type": BookingType.QUOTE_REQUIRED,
                "source_channel": "WEB",
                "problem_name": "Web booking request test",
            },
            format="json",
        )
        self.assertEqual(resp.status_code, status.HTTP_201_CREATED)
        data = resp.json()["data"]
        self.assertEqual(data["source_channel"], "WEB")
        self.assertEqual(data["business_model"], BookingBusinessModel.MANAGED)
        self.assertEqual(data["status"], BookingStatus.REQUESTED)

    def test_support_operated_full_managed_lifecycle_with_audit_attribution(self):
        """Support completes the entire Managed lifecycle with zero Customer/Tech API calls."""
        # Admin configures payment instructions & QR image; public config exposes both
        self.client.force_authenticate(user=self.admin)
        cfg_patch = self.client.patch(
            reverse("admin_ops:platform-config"),
            {
                "payment_instructions": "Pay via eSewa QR and reply on WhatsApp.",
                "payment_qr_image": self._dummy_photo("qr.jpg"),
            },
            format="multipart",
        )
        self.assertEqual(cfg_patch.status_code, status.HTTP_200_OK)
        self.assertEqual(cfg_patch.json()["data"]["payment_instructions"], "Pay via eSewa QR and reply on WhatsApp.")
        self.assertTrue(bool(cfg_patch.json()["data"]["payment_qr_url"]))

        self.client.force_authenticate(user=None)
        pub_cfg = self.client.get(reverse("public-config")).json()["data"]
        self.assertEqual(pub_cfg["payment_instructions"], "Pay via eSewa QR and reply on WhatsApp.")
        self.assertTrue(bool(pub_cfg["payment_qr_url"]))

        # Authenticate strictly as CUSTOMER_SUPPORT for the entire booking lifecycle
        self.client.force_authenticate(user=self.support)

        # 1. Support creates booking on behalf of customer
        created = self.client.post(
            reverse("bookings:booking-support-create"),
            {
                "customer_id": str(self.customer.id),
                "service_id": str(self.service.id),
                "street_address": "Tulsipur Chowk Ward 15",
                "ward_number": 15,
                "source_channel": "WHATSAPP",
                "booking_type": BookingType.QUOTE_REQUIRED,
                "problem_name": "Kitchen sink blockage",
            },
            format="json",
        )
        self.assertEqual(created.status_code, status.HTTP_201_CREATED)
        b_id = created.json()["data"]["id"]

        # 2. Support uploads customer-provided photo with source attribution
        cust_photo = self.client.post(
            reverse("bookings:booking-attachments", args=[b_id]),
            {
                "file": self._dummy_photo("problem.jpg"),
                "attachment_type": AttachmentType.CUSTOMER_PHOTO,
                "source_channel": "WHATSAPP",
                "description": "Sent by customer on WhatsApp",
            },
            format="multipart",
        )
        self.assertEqual(cust_photo.status_code, status.HTTP_201_CREATED)
        self.assertEqual(cust_photo.json()["data"]["source_channel"], "WHATSAPP")
        self.assertEqual(cust_photo.json()["data"]["provided_by_name"], self.customer.full_name)
        self.assertEqual(cust_photo.json()["data"]["uploaded_by_name"], self.support.full_name)

        # 3. Assign Tech A & record technician WhatsApp acceptance
        self.assertEqual(
            self.client.post(
                reverse("bookings:booking-assign-technician", args=[b_id]),
                {"technician_id": str(self.tech_a.id)},
                format="json",
            ).status_code,
            status.HTTP_200_OK,
        )
        acc = self.client.post(
            reverse("bookings:booking-accept", args=[b_id]),
            {"note": "Confirmed availability via WhatsApp", "channel": "WHATSAPP"},
            format="json",
        )
        self.assertEqual(acc.status_code, status.HTTP_200_OK)
        self.assertEqual(acc.json()["data"]["status"], BookingStatus.TECHNICIAN_ACCEPTED)

        # 4. Support creates, sends, and records WhatsApp customer approval for Price Estimate
        est = self.client.post(
            reverse("quotations:quotation-list-create", args=[b_id]),
            {
                "labour_cost": "1000.00",
                "items": [],
                "valid_until": (timezone.now() + timedelta(hours=48)).isoformat(),
            },
            format="json",
        )
        self.assertEqual(est.status_code, status.HTTP_201_CREATED)
        q_id = est.json()["data"]["id"]
        self.assertEqual(
            self.client.post(reverse("quotations:quotation-send", args=[b_id, q_id]), {}, format="json").status_code,
            status.HTTP_200_OK,
        )
        app_q = self.client.post(
            reverse("quotations:quotation-approve", args=[b_id, q_id]),
            {"approval_channel": "WHATSAPP", "approval_note": "Customer replied YES on WhatsApp"},
            format="json",
        )
        self.assertEqual(app_q.status_code, status.HTTP_200_OK)

        # 5. Confirm appointment -> Support records Start Work -> Upload After Photo -> Complete Work
        self.assertEqual(
            self.client.post(
                reverse("bookings:booking-confirm-appointment", args=[b_id]),
                {"scheduled_appointment_at": (timezone.now() + timedelta(hours=2)).isoformat()},
                format="json",
            ).status_code,
            status.HTTP_200_OK,
        )
        start_r = self.client.post(
            reverse("bookings:booking-start", args=[b_id]),
            {"note": "Technician arrived", "channel": "WHATSAPP"},
            format="json",
        )
        self.assertEqual(start_r.status_code, status.HTTP_200_OK)
        self.assertEqual(start_r.json()["data"]["status"], BookingStatus.IN_PROGRESS)

        after_photo = self.client.post(
            reverse("bookings:booking-attachments", args=[b_id]),
            {
                "file": self._dummy_photo("after_fix.jpg"),
                "attachment_type": AttachmentType.AFTER_PHOTO,
                "source_channel": "WHATSAPP",
            },
            format="multipart",
        )
        self.assertEqual(after_photo.status_code, status.HTTP_201_CREATED)
        self.assertEqual(after_photo.json()["data"]["provided_by_name"], self.tech_a_user.full_name)

        comp_r = self.client.post(
            reverse("bookings:booking-complete", args=[b_id]),
            {"note": "Technician finished job", "channel": "WHATSAPP"},
            format="json",
        )
        self.assertEqual(comp_r.status_code, status.HTTP_200_OK)
        self.assertEqual(comp_r.json()["data"]["status"], BookingStatus.WORK_SUBMITTED)

        # 6. Support records customer work confirmation -> AWAITING_PAYMENT
        conf_r = self.client.post(
            reverse("bookings:booking-confirm-completion", args=[b_id]),
            {"note": "Customer confirmed via WhatsApp", "channel": "WHATSAPP"},
            format="json",
        )
        self.assertEqual(conf_r.status_code, status.HTTP_200_OK)
        self.assertEqual(conf_r.json()["data"]["status"], BookingStatus.AWAITING_PAYMENT)

        # 7. Support Demo Payment blocked when ENABLE_DEMO_PAYMENTS=False
        with override_settings(ENABLE_DEMO_PAYMENTS=False):
            prod_block = self.client.post(
                reverse("booking-payment-record-demo", args=[b_id]),
                {"payment_method": "DEMO", "channel": "WHATSAPP"},
                format="json",
            )
            self.assertEqual(prod_block.status_code, status.HTTP_503_SERVICE_UNAVAILABLE)

        # Support records Demo Payment -> COMPLETED + 5% commission earning
        demo_pay = self.client.post(
            reverse("booking-payment-record-demo", args=[b_id]),
            {"payment_method": "DEMO", "channel": "WHATSAPP", "notes": "Screenshot verified in dev"},
            format="json",
        )
        self.assertEqual(demo_pay.status_code, status.HTTP_200_OK)
        self.assertTrue(demo_pay.json()["data"]["payment"]["is_demo"])
        self.assertEqual(demo_pay.json()["data"]["booking"]["status"], BookingStatus.COMPLETED)

        earning = TechnicianEarning.objects.get(booking_id=b_id)
        self.assertEqual(earning.commission_amount, Decimal("50.00"))
        self.assertEqual(earning.net_earning, Decimal("950.00"))

        # Verify Decision Maker vs Recorded By audit attribution in activity history
        history = self.client.get(reverse("bookings:booking-history", args=[b_id])).json()["data"]
        start_log = next(h for h in history if h["to_status"] == BookingStatus.IN_PROGRESS)
        self.assertEqual(start_log["decision_maker_name"], self.tech_a_user.full_name)
        self.assertEqual(start_log["recorded_by_name"], self.support.full_name)
        self.assertEqual(start_log["communication_channel"], "WHATSAPP")

        paid_log = next(h for h in history if h["to_status"] == BookingStatus.COMPLETED)
        self.assertEqual(paid_log["decision_maker_name"], self.customer.full_name)
        self.assertEqual(paid_log["recorded_by_name"], self.support.full_name)

    def test_eligible_technicians_includes_unmatched_verified_with_reasons_and_area_join_fix(self):
        from apps.services.models import Service
        from apps.technicians.services import compute_aggregate_service_availability

        other_service = Service.objects.filter(
            category=self.service.category,
            is_active=True,
        ).exclude(pk=self.service.pk).first()
        self.assertIsNotNone(other_service)

        # Newly verified technician offering a different service in the same category
        new_tech_user = User.objects.create_user(
            phone_number="9841000809",
            password="StrongPassword123!",
            first_name="Hari",
            last_name="Lal",
            role=UserRole.TECHNICIAN,
            phone_verified=True,
        )
        new_tech = TechnicianProfile.objects.get(user=new_tech_user)
        new_tech.verification_status = TechnicianVerificationStatus.VERIFIED
        new_tech.is_available = True
        new_tech.save()
        TechnicianService.objects.create(technician=new_tech, service=other_service)
        # Split areas that previously triggered a false-positive JOIN for (Ghorahi, Dang, Ward 15)
        TechnicianServiceArea.objects.create(technician=new_tech, city="Ghorahi", district="Dang", ward_number=1)
        TechnicianServiceArea.objects.create(technician=new_tech, city="Tulsipur", district="Dang", ward_number=None)

        # Create booking for self.service at Ghorahi, Dang, Ward 15
        self.client.force_authenticate(user=self.customer)
        create_resp = self.client.post(
            reverse("bookings:booking-list-create"),
            {
                "service_id": str(self.service.id),
                "address_id": str(self.address.id),
                "booking_type": BookingType.QUOTE_REQUIRED,
                "problem_name": "Need fitting",
            },
            format="json",
        )
        self.assertEqual(create_resp.status_code, status.HTTP_201_CREATED)
        b_id = create_resp.json()["data"]["id"]

        # Aggregate availability still excludes unmatched technician
        new_tech_exact_user = User.objects.create_user(
            phone_number="9841000810",
            password="StrongPassword123!",
            first_name="Suresh",
            last_name="AreaTest",
            role=UserRole.TECHNICIAN,
            phone_verified=True,
        )
        new_tech_exact = TechnicianProfile.objects.get(user=new_tech_exact_user)
        new_tech_exact.verification_status = TechnicianVerificationStatus.VERIFIED
        new_tech_exact.is_available = True
        new_tech_exact.save()
        TechnicianService.objects.create(technician=new_tech_exact, service=self.service)
        TechnicianServiceArea.objects.create(technician=new_tech_exact, city="Ghorahi", district="Dang", ward_number=1)
        TechnicianServiceArea.objects.create(technician=new_tech_exact, city="Tulsipur", district="Dang", ward_number=None)

        # Remove tech_a and tech_b availability so only new_tech/new_tech_exact remain
        self.tech_a.is_available = False
        self.tech_a.save(update_fields=["is_available"])
        self.tech_b.is_available = False
        self.tech_b.save(update_fields=["is_available"])

        agg = compute_aggregate_service_availability(
            service=self.service,
            city="Ghorahi",
            district="Dang",
            ward_number=15,
        )
        self.assertEqual(agg["availability_status"], "UNAVAILABLE")

        # Support Portal eligible-technicians endpoint surfaces all 4 verified techs with explicit reasons
        self.client.force_authenticate(user=self.support)
        elig_resp = self.client.get(reverse("bookings:booking-eligible-technicians", args=[b_id]))
        self.assertEqual(elig_resp.status_code, status.HTTP_200_OK)
        rows = {r["phone_number"]: r for r in elig_resp.json()["data"]}
        self.assertEqual(len(rows), 4)

        hari = rows[new_tech_user.phone_number]
        self.assertFalse(hari["eligible"])
        self.assertFalse(hari["matches_service"])
        self.assertEqual(hari["services"], [other_service.name])
        self.assertTrue(any("Does not offer" in msg for msg in hari["reasons"]))
        self.assertTrue(any("Does not cover" in msg for msg in hari["reasons"]))

        suresh = rows[new_tech_exact_user.phone_number]
        self.assertFalse(suresh["eligible"])
        self.assertTrue(suresh["matches_service"])
        self.assertTrue(any("Does not cover" in msg for msg in suresh["reasons"]))

        tech_a_row = rows[self.tech_a_user.phone_number]
        self.assertFalse(tech_a_row["eligible"])
        self.assertTrue(any("Currently marked unavailable" in msg for msg in tech_a_row["reasons"]))

    def test_support_confirm_manual_payment_with_optional_receipt_and_dual_notifications(self):
        from apps.notifications.models import Notification, NotificationType
        from apps.payments.models import Payment, PaymentMethod, PaymentStatus

        # Create booking -> assign tech_a -> accept -> quote -> send -> approve -> start -> after photo -> complete -> confirm
        self.client.force_authenticate(user=self.customer)
        create_resp = self.client.post(
            reverse("bookings:booking-list-create"),
            {
                "service_id": str(self.service.id),
                "address_id": str(self.address.id),
                "booking_type": BookingType.QUOTE_REQUIRED,
                "problem_name": "WhatsApp QR Payment Test",
            },
            format="json",
        )
        self.assertEqual(create_resp.status_code, status.HTTP_201_CREATED)
        b_id = create_resp.json()["data"]["id"]

        self.client.force_authenticate(user=self.support)
        self.client.post(
            reverse("bookings:booking-assign-technician", args=[b_id]),
            {"technician_id": str(self.tech_a.id)},
            format="json",
        )
        self.client.post(reverse("bookings:booking-accept", args=[b_id]), {}, format="json")
        q_resp = self.client.post(
            reverse("quotations:quotation-list-create", args=[b_id]),
            {
                "labour_cost": "1000.00",
                "material_cost": "0.00",
                "additional_cost": "0.00",
                "valid_until": (timezone.now() + timedelta(days=2)).isoformat(),
            },
            format="json",
        )
        q_id = q_resp.json()["data"]["id"]
        self.client.post(reverse("quotations:quotation-send", args=[b_id, q_id]), {}, format="json")
        self.client.post(
            reverse("quotations:quotation-approve", args=[b_id, q_id]),
            {"approval_channel": "WHATSAPP"},
            format="json",
        )
        self.client.post(reverse("bookings:booking-start", args=[b_id]), {}, format="json")
        self.client.post(
            reverse("bookings:booking-attachments", args=[b_id]),
            {"file": self._dummy_photo("after_manual.jpg"), "attachment_type": "AFTER_PHOTO"},
            format="multipart",
        )
        self.client.post(reverse("bookings:booking-complete", args=[b_id]), {}, format="json")
        conf_resp = self.client.post(reverse("bookings:booking-confirm-completion", args=[b_id]), {}, format="json")
        self.assertEqual(conf_resp.json()["data"]["status"], BookingStatus.AWAITING_PAYMENT)

        # Must work even when ENABLE_DEMO_PAYMENTS=False (real WhatsApp QR payment)
        with override_settings(ENABLE_DEMO_PAYMENTS=False):
            manual_resp = self.client.post(
                reverse("booking-payment-confirm-manual", args=[b_id]),
                {
                    "payment_method": PaymentMethod.ESEWA,
                    "channel": "WHATSAPP",
                    "transaction_reference": "ESW-TXN-998877",
                    "notes": "Verified customer eSewa QR screenshot",
                    "receipt_image": self._dummy_photo("receipt.jpg"),
                    "idempotency_key": f"manual-test-{b_id}",
                },
                format="multipart",
            )
        self.assertEqual(manual_resp.status_code, status.HTTP_200_OK)
        pay_data = manual_resp.json()["data"]["payment"]
        self.assertEqual(pay_data["status"], PaymentStatus.PAID)
        self.assertEqual(pay_data["payment_method"], PaymentMethod.ESEWA)
        self.assertFalse(pay_data["is_demo"])
        self.assertEqual(pay_data["transaction_reference"], "ESW-TXN-998877")
        self.assertTrue(pay_data["receipt_url"])
        self.assertEqual(manual_resp.json()["data"]["booking"]["status"], BookingStatus.COMPLETED)

        payment = Payment.objects.get(booking_id=b_id)
        self.assertFalse(payment.is_demo)
        self.assertTrue(bool(payment.receipt_image))

        # Earning recorded (5% commission)
        earning = TechnicianEarning.objects.get(booking_id=b_id)
        self.assertEqual(earning.commission_amount, Decimal("50.00"))
        self.assertEqual(earning.net_earning, Decimal("950.00"))

        # Both customer and technician receive PAYMENT_CONFIRMED notifications
        self.assertTrue(
            Notification.objects.filter(
                user=self.customer,
                reference_id=b_id,
                notification_type=NotificationType.PAYMENT_CONFIRMED,
            ).exists()
        )
        self.assertTrue(
            Notification.objects.filter(
                user=self.tech_a_user,
                reference_id=b_id,
                notification_type=NotificationType.PAYMENT_CONFIRMED,
            ).exists()
        )
        self.assertTrue(
            Notification.objects.filter(
                user=self.tech_a_user,
                reference_id=b_id,
                notification_type=NotificationType.EARNING_CREATED,
            ).exists()
        )

        # Receipt URL is visible to customer and hidden from technician
        self.client.force_authenticate(user=self.customer)
        cust_detail = self.client.get(reverse("bookings:booking-detail", args=[b_id])).json()["data"]
        self.assertTrue(cust_detail["payment_summary"]["receipt_url"])

        self.client.force_authenticate(user=self.tech_a_user)
        tech_detail = self.client.get(reverse("bookings:booking-detail", args=[b_id])).json()["data"]
        self.assertIsNone(tech_detail["payment_summary"]["receipt_url"])

        # Idempotent retry returns 200 without duplicating earning
        self.client.force_authenticate(user=self.support)
        retry_resp = self.client.post(
            reverse("booking-payment-confirm-manual", args=[b_id]),
            {
                "payment_method": PaymentMethod.ESEWA,
                "channel": "WHATSAPP",
                "idempotency_key": f"manual-test-{b_id}",
            },
            format="json",
        )
        self.assertEqual(retry_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(TechnicianEarning.objects.filter(booking_id=b_id).count(), 1)
