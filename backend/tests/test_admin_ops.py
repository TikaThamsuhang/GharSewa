"""Automated tests for Part 1 of the Admin Portal: admin_ops APIs, RBAC, and audit logging."""
from datetime import timedelta
from decimal import Decimal

from django.contrib.auth import get_user_model
from django.core.management import call_command
from django.urls import reverse
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APITestCase

from apps.accounts.models import UserRole
from apps.admin_ops.models import AdminAuditLog
from apps.bookings.models import Booking, BookingStatus, BookingType
from apps.customers.models import Address
from apps.payments.services import confirm_cash_payment
from apps.reviews.services import submit_review
from apps.services.models import Service, ServiceCategory
from apps.technicians.models import (
    TechnicianProfile,
    TechnicianVerificationLog,
    TechnicianVerificationStatus,
)

User = get_user_model()


class AdminPortalApiTests(APITestCase):
    """Verify RBAC security, stats, user suspension, catalog CRUD, moderation, and audit logs."""

    def setUp(self):
        call_command("seed_categories")
        self.service = Service.objects.first()

        self.customer = User.objects.create_user(
            phone_number="9841000501",
            password="StrongPassword123!",
            first_name="Suman",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.tech_user = User.objects.create_user(
            phone_number="9841000502",
            password="StrongPassword123!",
            first_name="Prakash",
            role=UserRole.TECHNICIAN,
            phone_verified=True,
        )
        self.tech_profile = TechnicianProfile.objects.get(user=self.tech_user)
        self.tech_profile.verification_status = TechnicianVerificationStatus.VERIFIED
        self.tech_profile.save()

        self.admin = User.objects.create_superuser(
            phone_number="9841000599",
            password="AdminPassword123!",
            first_name="Admin",
            last_name="GharSewa",
        )

    def test_non_admin_users_blocked_from_all_admin_endpoints(self):
        endpoints = [
            ("get", reverse("admin_ops:stats")),
            ("get", reverse("admin_ops:user-list")),
            ("post", reverse("admin_ops:user-toggle-active", args=[self.customer.id])),
            ("get", reverse("admin_ops:technician-list")),
            ("get", reverse("admin_ops:category-list-create")),
            ("post", reverse("admin_ops:category-list-create")),
            ("get", reverse("admin_ops:service-list-create")),
            ("get", reverse("admin_ops:quotation-list")),
            ("get", reverse("admin_ops:review-list")),
            ("get", reverse("admin_ops:audit-logs")),
            ("get", reverse("admin_ops:verification-logs")),
        ]
        for non_admin in (self.customer, self.tech_user):
            self.client.force_authenticate(user=non_admin)
            for method, url in endpoints:
                resp = getattr(self.client, method)(url, {}, format="json")
                self.assertEqual(resp.status_code, status.HTTP_403_FORBIDDEN, f"Failed on {method} {url}")

    def test_admin_stats_and_user_suspension_workflow(self):
        addr = Address.objects.create(user=self.customer, label="Home", street_address="Ghorahi-15")
        booking = Booking.objects.create(
            customer=self.customer,
            technician=self.tech_profile,
            service=self.service,
            address=addr,
            booking_type=BookingType.QUOTE_REQUIRED,
            description="Pipe repair",
            preferred_datetime=timezone.now() + timedelta(days=1),
            status=BookingStatus.COMPLETED,
            final_price=Decimal("2000.00"),
            confirmed_datetime=timezone.now(),
            technician_completed_at=timezone.now(),
            customer_confirmed_at=timezone.now(),
        )
        confirm_cash_payment(booking=booking, admin_user=self.admin, idempotency_key="adm-pay-1")

        self.client.force_authenticate(user=self.admin)
        stats_resp = self.client.get(reverse("admin_ops:stats"))
        self.assertEqual(stats_resp.status_code, status.HTTP_200_OK)
        stats = stats_resp.json()["data"]
        self.assertEqual(stats["technicians"]["verified"], 1)
        self.assertEqual(stats["bookings"]["completed"], 1)
        self.assertEqual(stats["payments"]["total_confirmed_npr"], "2000.00")

        # Cannot suspend self
        self_suspend = self.client.post(
            reverse("admin_ops:user-toggle-active", args=[self.admin.id]),
            {"is_active": False, "reason": "Test"},
            format="json",
        )
        self.assertEqual(self_suspend.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertEqual(self_suspend.json()["error"]["code"], "CANNOT_SUSPEND_SELF")

        # Suspending requires reason
        no_reason = self.client.post(
            reverse("admin_ops:user-toggle-active", args=[self.customer.id]),
            {"is_active": False},
            format="json",
        )
        self.assertEqual(no_reason.status_code, status.HTTP_400_BAD_REQUEST)

        # Suspend and reactivate customer with audit log
        suspend = self.client.post(
            reverse("admin_ops:user-toggle-active", args=[self.customer.id]),
            {"is_active": False, "reason": "Spam requests."},
            format="json",
        )
        self.assertEqual(suspend.status_code, status.HTTP_200_OK)
        self.assertFalse(User.objects.get(pk=self.customer.id).is_active)

        reactivate = self.client.post(
            reverse("admin_ops:user-toggle-active", args=[self.customer.id]),
            {"is_active": True, "reason": "Appeal approved."},
            format="json",
        )
        self.assertEqual(reactivate.status_code, status.HTTP_200_OK)
        self.assertTrue(User.objects.get(pk=self.customer.id).is_active)
        self.assertEqual(
            AdminAuditLog.objects.filter(target_type="USER", target_id=str(self.customer.id)).count(),
            2,
        )

    def test_admin_catalog_management_and_review_moderation(self):
        self.client.force_authenticate(user=self.admin)

        # Create category and service
        cat_resp = self.client.post(
            reverse("admin_ops:category-list-create"),
            {"name": "Solar & Inverter", "description": "Solar panel servicing", "display_order": 10},
            format="json",
        )
        self.assertEqual(cat_resp.status_code, status.HTTP_201_CREATED)
        cat_id = cat_resp.json()["data"]["id"]

        svc_resp = self.client.post(
            reverse("admin_ops:service-list-create"),
            {"category_id": cat_id, "name": "Solar Panel Cleaning", "description": "Roof panel wash"},
            format="json",
        )
        self.assertEqual(svc_resp.status_code, status.HTTP_201_CREATED)

        # Deactivate category -> hides from public categories endpoint
        self.client.patch(
            reverse("admin_ops:category-detail", args=[cat_id]),
            {"is_active": False},
            format="json",
        )
        self.assertFalse(ServiceCategory.objects.get(pk=cat_id).is_active)

        # Review moderation recalculates technician rating
        addr = Address.objects.create(user=self.customer, label="Home", street_address="Ghorahi-15")
        booking = Booking.objects.create(
            customer=self.customer,
            technician=self.tech_profile,
            service=self.service,
            address=addr,
            booking_type=BookingType.QUOTE_REQUIRED,
            description="Test",
            preferred_datetime=timezone.now() + timedelta(days=1),
            status=BookingStatus.COMPLETED,
            final_price=Decimal("500.00"),
            confirmed_datetime=timezone.now(),
            technician_completed_at=timezone.now(),
            customer_confirmed_at=timezone.now(),
        )
        review = submit_review(booking=booking, customer_user=self.customer, rating=5, comment="Great!")
        self.tech_profile.refresh_from_db()
        self.assertEqual(self.tech_profile.total_reviews, 1)

        hide_resp = self.client.post(
            reverse("admin_ops:review-toggle-visibility", args=[review.id]),
            {"is_visible": False, "reason": "Spam content"},
            format="json",
        )
        self.assertEqual(hide_resp.status_code, status.HTTP_200_OK)
        self.tech_profile.refresh_from_db()
        self.assertEqual(self.tech_profile.total_reviews, 0)
        self.assertEqual(self.tech_profile.average_rating, Decimal("0.00"))

        # Audit logs & verification logs endpoints accessible to admin
        audit_resp = self.client.get(reverse("admin_ops:audit-logs"))
        self.assertEqual(audit_resp.status_code, status.HTTP_200_OK)
        self.assertGreaterEqual(audit_resp.json()["meta"]["count"], 4)

        TechnicianVerificationLog.objects.create(
            technician=self.tech_profile,
            actor=self.admin,
            action="VERIFIED",
            from_status="PENDING_VERIFICATION",
            to_status="VERIFIED",
            reason="Checked",
        )
        ver_logs = self.client.get(reverse("admin_ops:verification-logs"))
        self.assertEqual(ver_logs.status_code, status.HTTP_200_OK)
        self.assertEqual(ver_logs.json()["meta"]["count"], 1)
