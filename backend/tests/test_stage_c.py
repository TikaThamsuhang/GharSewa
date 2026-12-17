"""Automated tests for Stage C: services, customers/addresses, and technician verification."""
from pathlib import Path
import tempfile

from django.contrib.auth import get_user_model
from django.core.files.uploadedfile import SimpleUploadedFile
from django.core.management import call_command
from django.test import override_settings
from django.urls import reverse
from rest_framework import status
from rest_framework.test import APITestCase

from apps.accounts.models import UserRole
from apps.customers.models import Address, CustomerProfile
from apps.services.models import Service, ServiceCategory
from apps.technicians.models import (
    IDDocumentType,
    TechnicianProfile,
    TechnicianVerificationLog,
    TechnicianVerificationStatus,
)

User = get_user_model()


class ServicesCatalogTests(APITestCase):
    """Verify category seeding and active-only filtering on public service endpoints."""

    def test_seed_categories_is_idempotent_and_lists_active_only(self):
        call_command("seed_categories")
        call_command("seed_categories")

        self.assertEqual(ServiceCategory.objects.count(), 9)
        list_resp = self.client.get(reverse("services:category-list"))
        self.assertEqual(list_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(len(list_resp.json()["data"]), 9)

        # Deactivating a category hides both it and its services from public endpoints
        plumbing = ServiceCategory.objects.get(name="Plumbing")
        plumbing.is_active = False
        plumbing.save()

        after_resp = self.client.get(reverse("services:category-list"))
        self.assertEqual(len(after_resp.json()["data"]), 8)

        detail_resp = self.client.get(reverse("services:category-detail", args=[plumbing.slug]))
        self.assertEqual(detail_resp.status_code, status.HTTP_404_NOT_FOUND)

        plumbing_svc = Service.objects.filter(category=plumbing).first()
        svc_detail = self.client.get(reverse("services:service-detail", args=[plumbing_svc.id]))
        self.assertEqual(svc_detail.status_code, status.HTTP_404_NOT_FOUND)


class CustomerProfileAndAddressTests(APITestCase):
    """Verify customer profile auto-creation and strict address ownership isolation."""

    def setUp(self):
        self.cust_a = User.objects.create_user(
            phone_number="9841000101",
            password="StrongPassword123!",
            first_name="Sita",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.cust_b = User.objects.create_user(
            phone_number="9841000102",
            password="StrongPassword123!",
            first_name="Gita",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.tech = User.objects.create_user(
            phone_number="9841000103",
            password="StrongPassword123!",
            role=UserRole.TECHNICIAN,
            phone_verified=True,
        )

    def test_customer_profile_auto_created_and_technician_blocked(self):
        self.assertTrue(CustomerProfile.objects.filter(user=self.cust_a).exists())

        self.client.force_authenticate(user=self.cust_a)
        resp = self.client.get(reverse("customers:profile"))
        self.assertEqual(resp.status_code, status.HTTP_200_OK)
        self.assertEqual(resp.json()["data"]["first_name"], "Sita")

        # Technician cannot access customer endpoints
        self.client.force_authenticate(user=self.tech)
        blocked = self.client.get(reverse("customers:profile"))
        self.assertEqual(blocked.status_code, status.HTTP_403_FORBIDDEN)

    def test_address_crud_default_switching_and_cross_customer_isolation(self):
        self.client.force_authenticate(user=self.cust_a)
        addr1_resp = self.client.post(
            reverse("customers:address-list"),
            {"label": "Home", "street_address": "Tulsipur Chowk", "ward_number": 15},
            format="json",
        )
        self.assertEqual(addr1_resp.status_code, status.HTTP_201_CREATED)
        addr1_id = addr1_resp.json()["data"]["id"]
        self.assertTrue(addr1_resp.json()["data"]["is_default"])

        # Second default unsets the first
        addr2_resp = self.client.post(
            reverse("customers:address-list"),
            {"label": "Office", "street_address": "BP Chowk", "ward_number": 14, "is_default": True},
            format="json",
        )
        self.assertEqual(addr2_resp.status_code, status.HTTP_201_CREATED)
        self.assertFalse(Address.objects.get(pk=addr1_id).is_default)

        # Customer B cannot access or delete Customer A's address
        self.client.force_authenticate(user=self.cust_b)
        other_get = self.client.get(reverse("customers:address-detail", args=[addr1_id]))
        self.assertEqual(other_get.status_code, status.HTTP_404_NOT_FOUND)
        other_del = self.client.delete(reverse("customers:address-detail", args=[addr1_id]))
        self.assertEqual(other_del.status_code, status.HTTP_404_NOT_FOUND)


@override_settings(ACTIVE_BUSINESS_MODEL="DIRECT")
class TechnicianVerificationAndSecurityTests(APITestCase):
    """Verify technician verification workflow, private ID storage, and VERIFIED-only visibility."""

    def setUp(self):
        self.temp_private_dir = tempfile.TemporaryDirectory()
        self.override = override_settings(PRIVATE_STORAGE_ROOT=Path(self.temp_private_dir.name))
        self.override.enable()

        call_command("seed_categories")
        self.service = Service.objects.first()

        self.customer = User.objects.create_user(
            phone_number="9841000201",
            password="StrongPassword123!",
            role=UserRole.CUSTOMER,
            phone_verified=True,
        )
        self.tech_user = User.objects.create_user(
            phone_number="9841000202",
            password="StrongPassword123!",
            first_name="Bikash",
            last_name="Chaudhary",
            role=UserRole.TECHNICIAN,
            phone_verified=True,
        )
        self.admin = User.objects.create_superuser(
            phone_number="9841000299",
            password="AdminPassword123!",
        )
        self.profile = TechnicianProfile.objects.get(user=self.tech_user)

    def tearDown(self):
        self.override.disable()
        self.temp_private_dir.cleanup()

    def _dummy_id_file(self, name="citizenship.png"):
        return SimpleUploadedFile(name, b"\x89PNG\r\n\x1a\nfake-image-bytes", content_type="image/png")

    def test_unverified_technician_hidden_from_public_search_and_detail(self):
        list_resp = self.client.get(reverse("technicians:public-list"))
        self.assertEqual(list_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(list_resp.json()["meta"]["count"], 0)

        detail_resp = self.client.get(reverse("technicians:public-detail", args=[self.profile.id]))
        self.assertEqual(detail_resp.status_code, status.HTTP_404_NOT_FOUND)

    def test_full_verification_reject_resubmit_verify_and_suspend_workflow(self):
        # 1. Technician adds a service and area, and uploads citizenship document
        self.client.force_authenticate(user=self.tech_user)
        svc_resp = self.client.post(
            reverse("technicians:own-service-list"),
            {"service_id": str(self.service.id), "min_price": "500.00", "max_price": "1500.00"},
            format="json",
        )
        self.assertEqual(svc_resp.status_code, status.HTTP_201_CREATED)

        area_resp = self.client.post(
            reverse("technicians:own-area-list"),
            {"city": "Ghorahi", "district": "Dang", "ward_number": 15},
            format="json",
        )
        self.assertEqual(area_resp.status_code, status.HTTP_201_CREATED)

        upload_resp = self.client.post(
            reverse("technicians:submit-verification"),
            {
                "id_document": self._dummy_id_file(),
                "id_document_type": IDDocumentType.CITIZENSHIP,
                "id_document_number": "52-01-75-00123",
            },
            format="multipart",
        )
        self.assertEqual(upload_resp.status_code, status.HTTP_200_OK)
        self.assertTrue(upload_resp.json()["data"]["has_id_document"])
        self.assertNotIn("id_document", upload_resp.json()["data"])

        # 2. Customer and Technician CANNOT access private ID document endpoint
        id_url = reverse("technicians:admin-id-document", args=[self.profile.id])
        self.assertEqual(self.client.get(id_url).status_code, status.HTTP_403_FORBIDDEN)
        self.client.force_authenticate(user=self.customer)
        self.assertEqual(self.client.get(id_url).status_code, status.HTTP_403_FORBIDDEN)
        self.assertEqual(
            self.client.post(
                reverse("technicians:admin-decision", args=[self.profile.id]),
                {"status": TechnicianVerificationStatus.VERIFIED},
                format="json",
            ).status_code,
            status.HTTP_403_FORBIDDEN,
        )

        # 3. Admin accesses private ID document and rejects without reason -> blocked
        self.client.force_authenticate(user=self.admin)
        admin_doc = self.client.get(id_url)
        self.assertEqual(admin_doc.status_code, status.HTTP_200_OK)

        decision_url = reverse("technicians:admin-decision", args=[self.profile.id])
        no_reason_reject = self.client.post(
            decision_url,
            {"status": TechnicianVerificationStatus.REJECTED},
            format="json",
        )
        self.assertEqual(no_reason_reject.status_code, status.HTTP_400_BAD_REQUEST)

        # Admin rejects with reason
        reject_resp = self.client.post(
            decision_url,
            {"status": TechnicianVerificationStatus.REJECTED, "reason": "Photo is blurry."},
            format="json",
        )
        self.assertEqual(reject_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(reject_resp.json()["data"]["verification_status"], TechnicianVerificationStatus.REJECTED)

        # 4. Rejected technician resubmits corrected document -> resets to PENDING_VERIFICATION
        self.client.force_authenticate(user=self.tech_user)
        resubmit_resp = self.client.post(
            reverse("technicians:submit-verification"),
            {
                "id_document": self._dummy_id_file("citizenship_clear.png"),
                "id_document_type": IDDocumentType.CITIZENSHIP,
                "id_document_number": "52-01-75-00123",
            },
            format="multipart",
        )
        self.assertEqual(resubmit_resp.status_code, status.HTTP_200_OK)
        self.assertEqual(
            resubmit_resp.json()["data"]["verification_status"],
            TechnicianVerificationStatus.PENDING_VERIFICATION,
        )

        # 5. Admin verifies technician -> now visible in public search with verification badge
        self.client.force_authenticate(user=self.admin)
        verify_resp = self.client.post(
            decision_url,
            {"status": TechnicianVerificationStatus.VERIFIED, "reason": "Citizenship verified."},
            format="json",
        )
        self.assertEqual(verify_resp.status_code, status.HTTP_200_OK)
        self.assertTrue(verify_resp.json()["data"]["is_verified"])

        # Technician toggles availability independently of verification_status
        self.client.force_authenticate(user=self.tech_user)
        avail_resp = self.client.patch(
            reverse("technicians:own-profile"),
            {"is_available": False},
            format="json",
        )
        self.assertEqual(avail_resp.status_code, status.HTTP_200_OK)
        self.assertFalse(avail_resp.json()["data"]["is_available"])
        self.assertTrue(avail_resp.json()["data"]["is_verified"])

        # Public search finds verified technician (and omits private phone/ID fields)
        self.client.force_authenticate(user=None)
        public_list = self.client.get(reverse("technicians:public-list"), {"city": "Ghorahi"})
        self.assertEqual(public_list.status_code, status.HTTP_200_OK)
        self.assertEqual(public_list.json()["meta"]["count"], 1)
        public_item = public_list.json()["data"][0]
        self.assertTrue(public_item["is_verified"])
        self.assertNotIn("phone_number", public_item)
        self.assertNotIn("id_document", public_item)

        # 6. Admin suspends verified technician -> immediately hidden from public search
        self.client.force_authenticate(user=self.admin)
        suspend_resp = self.client.post(
            decision_url,
            {"status": TechnicianVerificationStatus.SUSPENDED, "reason": "Policy violation."},
            format="json",
        )
        self.assertEqual(suspend_resp.status_code, status.HTTP_200_OK)
        self.client.force_authenticate(user=None)
        after_suspend = self.client.get(reverse("technicians:public-list"))
        self.assertEqual(after_suspend.json()["meta"]["count"], 0)

        # Audit log recorded every action: SUBMITTED -> REJECTED -> RESUBMITTED -> VERIFIED -> SUSPENDED
        actions = list(
            TechnicianVerificationLog.objects.filter(technician=self.profile)
            .order_by("created_at")
            .values_list("action", flat=True)
        )
        self.assertEqual(actions, ["SUBMITTED", "REJECTED", "RESUBMITTED", "VERIFIED", "SUSPENDED"])
