"""Automated tests for Stage D: Booking state machine, INSPECTION_FIRST, Quotations, Direct Agreements, and Security."""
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
from apps.bookings.models import Booking, BookingActivityLog, BookingStatus, BookingType
from apps.customers.models import Address
from apps.quotations.models import Quotation, QuotationStatus
from apps.services.models import Service
from apps.technicians.models import (
    TechnicianProfile,
    TechnicianService,
    TechnicianVerificationStatus,
)

User = get_user_model()


@override_settings(ACTIVE_BUSINESS_MODEL="DIRECT")
class StageDBookingAndQuotationTests(APITestCase):
    """Comprehensive tests covering booking workflows, quotation versioning/expiry, and role isolation."""

    def setUp(self):
        call_command("seed_categories")
        self.service = Service.objects.first()
        self.other_service = Service.objects.last()

        self.customer_a = User.objects.create_user(
            phone_number="9841000301",
            password="StrongPassword123!",
            first_name="Asha",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.customer_b = User.objects.create_user(
            phone_number="9841000302",
            password="StrongPassword123!",
            first_name="Bina",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.tech_user = User.objects.create_user(
            phone_number="9841000303",
            password="StrongPassword123!",
            first_name="Ramesh",
            role=UserRole.TECHNICIAN,
            phone_verified=True,
        )
        self.unverified_tech_user = User.objects.create_user(
            phone_number="9841000304",
            password="StrongPassword123!",
            first_name="Suresh",
            role=UserRole.TECHNICIAN,
            phone_verified=True,
        )
        self.admin = User.objects.create_superuser(
            phone_number="9841000399",
            password="AdminPassword123!",
        )

        self.tech_profile = TechnicianProfile.objects.get(user=self.tech_user)
        self.tech_profile.verification_status = TechnicianVerificationStatus.VERIFIED
        self.tech_profile.save()
        TechnicianService.objects.create(technician=self.tech_profile, service=self.service)

        self.unverified_profile = TechnicianProfile.objects.get(user=self.unverified_tech_user)
        TechnicianService.objects.create(technician=self.unverified_profile, service=self.service)

        self.addr_a = Address.objects.create(
            user=self.customer_a,
            label="Home",
            street_address="Sahid Gate, Ghorahi",
            ward_number=15,
            is_default=True,
        )
        self.addr_b = Address.objects.create(
            user=self.customer_b,
            label="Home",
            street_address="Naya Bazar",
            ward_number=14,
            is_default=True,
        )

    def _create_booking(self, booking_type=BookingType.QUOTE_REQUIRED):
        self.client.force_authenticate(user=self.customer_a)
        return self.client.post(
            reverse("bookings:booking-list-create"),
            {
                "technician_id": str(self.tech_profile.id),
                "service_id": str(self.service.id),
                "address_id": str(self.addr_a.id),
                "booking_type": booking_type,
                "description": "Kitchen sink pipe leaking.",
                "preferred_datetime": (timezone.now() + timedelta(days=1)).isoformat(),
            },
            format="json",
        )

    def test_booking_creation_security_gates(self):
        self.client.force_authenticate(user=self.customer_a)

        # Cannot book unverified technician
        unverified = self.client.post(
            reverse("bookings:booking-list-create"),
            {
                "technician_id": str(self.unverified_profile.id),
                "service_id": str(self.service.id),
                "address_id": str(self.addr_a.id),
                "booking_type": BookingType.QUOTE_REQUIRED,
                "description": "Test",
                "preferred_datetime": (timezone.now() + timedelta(days=1)).isoformat(),
            },
            format="json",
        )
        self.assertEqual(unverified.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(unverified.json()["error"]["code"], "TECHNICIAN_NOT_VERIFIED")

        # Cannot use another customer's address
        other_addr = self.client.post(
            reverse("bookings:booking-list-create"),
            {
                "technician_id": str(self.tech_profile.id),
                "service_id": str(self.service.id),
                "address_id": str(self.addr_b.id),
                "booking_type": BookingType.QUOTE_REQUIRED,
                "description": "Test",
                "preferred_datetime": (timezone.now() + timedelta(days=1)).isoformat(),
            },
            format="json",
        )
        self.assertEqual(other_addr.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(other_addr.json()["error"]["code"], "INVALID_ADDRESS")

        # Cannot book a service the technician does not offer
        wrong_service = self.client.post(
            reverse("bookings:booking-list-create"),
            {
                "technician_id": str(self.tech_profile.id),
                "service_id": str(self.other_service.id),
                "address_id": str(self.addr_a.id),
                "booking_type": BookingType.QUOTE_REQUIRED,
                "description": "Test",
                "preferred_datetime": (timezone.now() + timedelta(days=1)).isoformat(),
            },
            format="json",
        )
        self.assertEqual(wrong_service.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(wrong_service.json()["error"]["code"], "TECHNICIAN_SERVICE_UNAVAILABLE")

    def test_quote_required_workflow_versioning_expiry_and_isolation(self):
        create_resp = self._create_booking(BookingType.QUOTE_REQUIRED)
        self.assertEqual(create_resp.status_code, status.HTTP_201_CREATED)
        booking_id = create_resp.json()["data"]["id"]

        # Unrelated Customer B cannot access Customer A's private booking
        self.client.force_authenticate(user=self.customer_b)
        self.assertEqual(
            self.client.get(reverse("bookings:booking-detail", args=[booking_id])).status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # Unrelated technician cannot accept
        self.client.force_authenticate(user=self.unverified_tech_user)
        self.assertEqual(
            self.client.post(reverse("bookings:booking-accept", args=[booking_id]), {}, format="json").status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # Assigned technician accepts
        self.client.force_authenticate(user=self.tech_user)
        self.assertEqual(
            self.client.post(reverse("bookings:booking-accept", args=[booking_id]), {}, format="json").status_code,
            status.HTTP_200_OK,
        )

        # Inspection scheduling is rejected on QUOTE_REQUIRED bookings
        bad_inspect = self.client.post(
            reverse("bookings:booking-schedule-inspection", args=[booking_id]),
            {"inspection_scheduled_at": (timezone.now() + timedelta(hours=3)).isoformat()},
            format="json",
        )
        self.assertEqual(bad_inspect.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(bad_inspect.json()["error"]["code"], "INVALID_BOOKING_TYPE")

        # Cannot start work before customer approval/confirmation
        premature_start = self.client.post(reverse("bookings:booking-start", args=[booking_id]), {}, format="json")
        self.assertEqual(premature_start.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(premature_start.json()["error"]["code"], "BOOKING_INVALID_TRANSITION")

        # Technician submits quotation v1
        quotes_url = reverse("quotations:quotation-list-create", args=[booking_id])
        q1_resp = self.client.post(
            quotes_url,
            {
                "labour_cost": "1000.00",
                "material_cost": "500.00",
                "additional_cost": "100.00",
                "description": "Replace copper joint and elbow pipe.",
                "valid_until": (timezone.now() + timedelta(hours=24)).isoformat(),
            },
            format="json",
        )
        self.assertEqual(q1_resp.status_code, status.HTTP_201_CREATED)
        q1_id = q1_resp.json()["data"]["id"]
        self.assertEqual(q1_resp.json()["data"]["version"], 1)
        self.assertEqual(Decimal(q1_resp.json()["data"]["total_amount"]), Decimal("1600.00"))

        # Technician CANNOT approve their own quotation
        self.assertEqual(
            self.client.post(
                reverse("quotations:quotation-approve", args=[booking_id, q1_id]), {}, format="json"
            ).status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # Another customer CANNOT approve Customer A's quotation
        self.client.force_authenticate(user=self.customer_b)
        self.assertEqual(
            self.client.post(
                reverse("quotations:quotation-approve", args=[booking_id, q1_id]), {}, format="json"
            ).status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # Customer A rejects v1 with reason
        self.client.force_authenticate(user=self.customer_a)
        reject_v1 = self.client.post(
            reverse("quotations:quotation-reject", args=[booking_id, q1_id]),
            {"reason": "Too expensive"},
            format="json",
        )
        self.assertEqual(reject_v1.status_code, status.HTTP_200_OK)
        self.assertEqual(reject_v1.json()["data"]["status"], QuotationStatus.REJECTED)
        self.assertIsNotNone(reject_v1.json()["data"]["customer_response_at"])

        # Technician submits revised v2 quotation -> later expires
        self.client.force_authenticate(user=self.tech_user)
        q2_resp = self.client.post(
            quotes_url,
            {
                "labour_cost": "800.00",
                "material_cost": "400.00",
                "additional_cost": "0.00",
                "description": "Revised quote.",
                "valid_until": (timezone.now() + timedelta(hours=12)).isoformat(),
            },
            format="json",
        )
        self.assertEqual(q2_resp.status_code, status.HTTP_201_CREATED)
        q2_id = q2_resp.json()["data"]["id"]
        self.assertEqual(q2_resp.json()["data"]["version"], 2)

        # Force expiry on v2 -> customer approval must fail with QUOTATION_EXPIRED
        Quotation.objects.filter(pk=q2_id).update(valid_until=timezone.now() - timedelta(minutes=5))
        self.client.force_authenticate(user=self.customer_a)
        expired_approve = self.client.post(
            reverse("quotations:quotation-approve", args=[booking_id, q2_id]), {}, format="json"
        )
        self.assertEqual(expired_approve.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(expired_approve.json()["error"]["code"], "QUOTATION_EXPIRED")
        self.assertEqual(Quotation.objects.get(pk=q2_id).status, QuotationStatus.EXPIRED)

        # Technician submits v3 -> Customer A approves -> Booking becomes CONFIRMED
        self.client.force_authenticate(user=self.tech_user)
        q3_resp = self.client.post(
            quotes_url,
            {
                "labour_cost": "750.00",
                "material_cost": "400.00",
                "additional_cost": "50.00",
                "description": "Final revised quote.",
                "valid_until": (timezone.now() + timedelta(hours=24)).isoformat(),
            },
            format="json",
        )
        self.assertEqual(q3_resp.status_code, status.HTTP_201_CREATED)
        q3_id = q3_resp.json()["data"]["id"]
        self.assertEqual(q3_resp.json()["data"]["version"], 3)

        # All 3 versions preserved intact
        self.assertEqual(Quotation.objects.filter(booking_id=booking_id).count(), 3)

        self.client.force_authenticate(user=self.customer_a)
        approve_v3 = self.client.post(
            reverse("quotations:quotation-approve", args=[booking_id, q3_id]), {}, format="json"
        )
        self.assertEqual(approve_v3.status_code, status.HTTP_200_OK)

        booking = Booking.objects.get(pk=booking_id)
        self.assertEqual(booking.status, BookingStatus.CONFIRMED)
        self.assertEqual(booking.final_price, Decimal("1200.00"))

        # Technician starts and completes work, Customer confirms completion
        self.client.force_authenticate(user=self.tech_user)
        self.assertEqual(
            self.client.post(reverse("bookings:booking-start", args=[booking_id]), {}, format="json").status_code,
            status.HTTP_200_OK,
        )
        self.assertEqual(
            self.client.post(reverse("bookings:booking-complete", args=[booking_id]), {}, format="json").status_code,
            status.HTTP_200_OK,
        )

        self.client.force_authenticate(user=self.customer_a)
        confirm_resp = self.client.post(
            reverse("bookings:booking-confirm-completion", args=[booking_id]), {}, format="json"
        )
        self.assertEqual(confirm_resp.status_code, status.HTTP_200_OK)
        self.assertIsNotNone(confirm_resp.json()["data"]["customer_confirmed_at"])

    def test_inspection_first_with_direct_agreement_and_admin_dispute_resolution(self):
        create_resp = self._create_booking(BookingType.INSPECTION_FIRST)
        self.assertEqual(create_resp.status_code, status.HTTP_201_CREATED)
        booking_id = create_resp.json()["data"]["id"]

        # Accept -> Schedule Inspection -> Complete Inspection
        self.client.force_authenticate(user=self.tech_user)
        self.assertEqual(
            self.client.post(reverse("bookings:booking-accept", args=[booking_id]), {}, format="json").status_code,
            status.HTTP_200_OK,
        )
        self.assertEqual(
            self.client.post(
                reverse("bookings:booking-schedule-inspection", args=[booking_id]),
                {"inspection_scheduled_at": (timezone.now() + timedelta(hours=2)).isoformat()},
                format="json",
            ).status_code,
            status.HTTP_200_OK,
        )
        complete_insp = self.client.post(
            reverse("bookings:booking-complete-inspection", args=[booking_id]),
            {"inspection_notes": "Checked main valve; needs washer replacement."},
            format="json",
        )
        self.assertEqual(complete_insp.status_code, status.HTTP_200_OK)
        self.assertEqual(complete_insp.json()["data"]["status"], BookingStatus.INSPECTION_COMPLETED)

        # Technician proposes direct price agreement -> still INSPECTION_COMPLETED until customer approves
        propose_resp = self.client.post(
            reverse("bookings:booking-direct-propose", args=[booking_id]),
            {"agreed_price": "950.00", "agreement_description": "Valve washer replacement agreed on site."},
            format="json",
        )
        self.assertEqual(propose_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(propose_resp.json()["data"]["status"], BookingStatus.INSPECTION_COMPLETED)

        # Technician CANNOT start work before customer approves direct agreement
        self.assertEqual(
            self.client.post(reverse("bookings:booking-start", args=[booking_id]), {}, format="json").status_code,
            status.HTTP_400_BAD_REQUEST,
        )
        # Technician CANNOT approve their own direct agreement
        self.assertEqual(
            self.client.post(reverse("bookings:booking-direct-approve", args=[booking_id]), {}, format="json").status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # Customer approves direct agreement -> CONFIRMED
        self.client.force_authenticate(user=self.customer_a)
        approve_direct = self.client.post(
            reverse("bookings:booking-direct-approve", args=[booking_id]), {}, format="json"
        )
        self.assertEqual(approve_direct.status_code, status.HTTP_200_OK)
        self.assertEqual(approve_direct.json()["data"]["status"], BookingStatus.CONFIRMED)
        self.assertEqual(Decimal(approve_direct.json()["data"]["final_price"]), Decimal("950.00"))
        self.assertIsNotNone(approve_direct.json()["data"]["direct_agreement_approved_at"])

        # Start work -> Customer raises dispute -> Only Admin can resolve
        self.client.force_authenticate(user=self.tech_user)
        self.assertEqual(
            self.client.post(reverse("bookings:booking-start", args=[booking_id]), {}, format="json").status_code,
            status.HTTP_200_OK,
        )

        self.client.force_authenticate(user=self.customer_a)
        dispute_resp = self.client.post(
            reverse("bookings:booking-dispute", args=[booking_id]),
            {"reason": "Technician used wrong valve size."},
            format="json",
        )
        self.assertEqual(dispute_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(dispute_resp.json()["data"]["status"], BookingStatus.DISPUTED)

        # Customer and Technician cannot resolve disputes
        resolve_url = reverse("bookings:booking-resolve-dispute", args=[booking_id])
        self.assertEqual(
            self.client.post(resolve_url, {"status": BookingStatus.COMPLETED, "reason": "Self resolve"}, format="json").status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # Admin resolves dispute as CANCELLED with recorded reason
        self.client.force_authenticate(user=self.admin)
        admin_resolve = self.client.post(
            resolve_url,
            {"status": BookingStatus.CANCELLED, "reason": "Verified issue; booking cancelled."},
            format="json",
        )
        self.assertEqual(admin_resolve.status_code, status.HTTP_200_OK)
        self.assertEqual(admin_resolve.json()["data"]["status"], BookingStatus.CANCELLED)

        actions = list(
            BookingActivityLog.objects.filter(booking_id=booking_id)
            .order_by("created_at")
            .values_list("action", flat=True)
        )
        self.assertIn("INSPECTION_COMPLETED", actions)
        self.assertIn("DIRECT_AGREEMENT_PROPOSED", actions)
        self.assertIn("DIRECT_AGREEMENT_APPROVED", actions)
        self.assertIn("BOOKING_DISPUTED", actions)
        self.assertIn("DISPUTE_RESOLVED", actions)

    def test_inspection_first_with_formal_quotation(self):
        create_resp = self._create_booking(BookingType.INSPECTION_FIRST)
        booking_id = create_resp.json()["data"]["id"]

        self.client.force_authenticate(user=self.tech_user)
        self.client.post(reverse("bookings:booking-accept", args=[booking_id]), {}, format="json")
        self.client.post(
            reverse("bookings:booking-schedule-inspection", args=[booking_id]),
            {"inspection_scheduled_at": (timezone.now() + timedelta(hours=2)).isoformat()},
            format="json",
        )
        self.client.post(
            reverse("bookings:booking-complete-inspection", args=[booking_id]),
            {"inspection_notes": "Needs motor coil replacement."},
            format="json",
        )

        # Submit formal quotation after inspection
        quote_resp = self.client.post(
            reverse("quotations:quotation-list-create", args=[booking_id]),
            {
                "labour_cost": "1200.00",
                "material_cost": "2500.00",
                "additional_cost": "0.00",
                "description": "Coil replacement + labor.",
                "valid_until": (timezone.now() + timedelta(days=2)).isoformat(),
            },
            format="json",
        )
        self.assertEqual(quote_resp.status_code, status.HTTP_201_CREATED)
        q_id = quote_resp.json()["data"]["id"]
        self.assertEqual(Booking.objects.get(pk=booking_id).status, BookingStatus.QUOTATION_SENT)

        self.client.force_authenticate(user=self.customer_a)
        approve_resp = self.client.post(
            reverse("quotations:quotation-approve", args=[booking_id, q_id]), {}, format="json"
        )
        self.assertEqual(approve_resp.status_code, status.HTTP_200_OK)
        booking = Booking.objects.get(pk=booking_id)
        self.assertEqual(booking.status, BookingStatus.CONFIRMED)
        self.assertEqual(booking.final_price, Decimal("3700.00"))
